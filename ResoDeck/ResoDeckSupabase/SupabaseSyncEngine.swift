import Combine
import Foundation
import Network
import Supabase
import SwiftData
import WidgetKit

@MainActor
final class SupabaseSyncEngine: ObservableObject {
    @Published private(set) var status = "Sign in to sync"
    @Published private(set) var pendingCount = 0
    @Published private(set) var lastError: String?

    private var client: SupabaseClient?
    private var context: ModelContext?
    private var userID: UUID?
    private var localChangeObserver: NSObjectProtocol?
    private var removeChannel: (() async -> Void)?
    private var realtimeSubscriptions: [RealtimeSubscription] = []
    private var retryTask: Task<Void, Never>?
    private var realtimeIssue: String?
    private let networkMonitor = NWPathMonitor()
    private var networkIsAvailable = true
    private var isSyncing = false
    private var syncRequestedAgain = false

    init() {
        networkMonitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.networkIsAvailable = path.status == .satisfied
                if self.networkIsAvailable {
                    await self.synchronize()
                } else {
                    self.updateOfflineQueueStatus()
                }
            }
        }
        networkMonitor.start(queue: DispatchQueue(label: "com.param.resodeck.network-monitor"))
    }

    deinit {
        networkMonitor.cancel()
    }

    func start(client: SupabaseClient, userID: UUID, container: ModelContainer) async {
        if self.userID == userID, self.client != nil {
            await synchronize()
            return
        }

        await stop()
        self.client = client
        self.userID = userID
        context = ModelContext(container)
        status = networkIsAvailable ? "Syncing..." : "Offline queue: 0"
        lastError = nil

        localChangeObserver = NotificationCenter.default.addObserver(
            forName: ResoDeckLocalChange.notification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.synchronize()
            }
        }

        await subscribeRealtime(client: client, userID: userID)
        await synchronize()
    }

    func stop() async {
        retryTask?.cancel()
        retryTask = nil
        if let localChangeObserver {
            NotificationCenter.default.removeObserver(localChangeObserver)
            self.localChangeObserver = nil
        }
        if let removeChannel {
            await removeChannel()
            self.removeChannel = nil
        }
        realtimeSubscriptions.removeAll()
        client = nil
        context = nil
        userID = nil
        realtimeIssue = nil
        pendingCount = 0
        lastError = nil
        status = "Sign in to sync"
    }

    func synchronize() async {
        guard let client, let context, let userID else { return }
        guard networkIsAvailable else {
            updateOfflineQueueStatus()
            return
        }
        guard !isSyncing else {
            syncRequestedAgain = true
            return
        }

        isSyncing = true
        defer { isSyncing = false }

        repeat {
            syncRequestedAgain = false
            status = "Syncing..."
            do {
                try await synchronizeOnce(client: client, context: context, userID: userID)
                pendingCount = try pendingChanges(in: context, userID: userID)
                status = pendingCount == 0 ? "Synced" : "Offline queue: \(pendingCount)"
                lastError = realtimeIssue
                if realtimeIssue == nil {
                    retryTask?.cancel()
                    retryTask = nil
                } else {
                    scheduleRetry()
                }
            } catch {
                lastError = error.localizedDescription
                updateOfflineQueueStatus()
                scheduleRetry()
                return
            }
        } while syncRequestedAgain
    }

    private func pendingChanges(in context: ModelContext, userID: UUID) throws -> Int {
        let userIDString = userID.uuidString
        let items = try context.fetch(FetchDescriptor<TrackableItemEntity>())
            .filter { $0.needsSync && ($0.syncUserID == nil || $0.syncUserID == userIDString) }
        let expenses = try context.fetch(FetchDescriptor<ExpenseEntity>())
            .filter { $0.needsSync && ($0.syncUserID == nil || $0.syncUserID == userIDString) }
        let challenges = try context.fetch(FetchDescriptor<ChallengeBrief>())
            .filter { $0.needsSync && ($0.syncUserID == nil || $0.syncUserID == userIDString) }
        return items.count + expenses.count + challenges.count
    }

    private func updateOfflineQueueStatus() {
        guard let context, let userID else { return }
        do {
            pendingCount = try pendingChanges(in: context, userID: userID)
            status = "Offline queue: \(pendingCount)"
        } catch {
            lastError = "Couldn't count queued changes: \(error.localizedDescription)"
        }
    }

    private func subscribeRealtime(client: SupabaseClient, userID: UUID) async {
        if let removeChannel {
            await removeChannel()
            self.removeChannel = nil
        }
        realtimeSubscriptions.removeAll()

        let channel = client.channel("resodeck-\(userID.uuidString)")
        let filter = RealtimePostgresFilter.eq("user_id", value: userID.uuidString)
        realtimeSubscriptions = [
            channel.onPostgresChange(
                AnyAction.self,
                schema: "public",
                table: "trackable_items",
                filter: filter
            ) { [weak self] _ in
                Task { @MainActor [weak self] in await self?.synchronize() }
            },
            channel.onPostgresChange(
                AnyAction.self,
                schema: "public",
                table: "expenses",
                filter: filter
            ) { [weak self] _ in
                Task { @MainActor [weak self] in await self?.synchronize() }
            },
            channel.onPostgresChange(
                AnyAction.self,
                schema: "public",
                table: "challenge_briefs",
                filter: filter
            ) { [weak self] _ in
                Task { @MainActor [weak self] in await self?.synchronize() }
            }
        ]
        removeChannel = { await client.removeChannel(channel) }
        do {
            try await channel.subscribeWithError()
            realtimeIssue = nil
        } catch {
            realtimeIssue = error.localizedDescription
            scheduleRetry()
        }
    }

    private func scheduleRetry() {
        guard retryTask == nil else { return }
        retryTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .seconds(30))
            } catch {
                return
            }
            guard let self, let client = self.client, let userID = self.userID else { return }
            self.retryTask = nil
            if self.realtimeIssue != nil {
                await self.subscribeRealtime(client: client, userID: userID)
            }
            await self.synchronize()
        }
    }

    private func synchronizeOnce(
        client: SupabaseClient,
        context: ModelContext,
        userID: UUID
    ) async throws {
        let userIDString = userID.uuidString
        let remoteItems: [TrackableItemRecord] = try await client
            .from("trackable_items")
            .select()
            .eq("user_id", value: userIDString)
            .execute()
            .value
        let remoteExpenses: [ExpenseRecord] = try await client
            .from("expenses")
            .select()
            .eq("user_id", value: userIDString)
            .execute()
            .value
        let remoteChallenges: [ChallengeBriefRecord] = try await client
            .from("challenge_briefs")
            .select()
            .eq("user_id", value: userIDString)
            .execute()
            .value

        let changedReminderItems = try merge(
            remoteItems,
            userID: userIDString,
            in: context
        )
        try merge(remoteExpenses, userID: userIDString, in: context)
        try merge(remoteChallenges, userID: userIDString, in: context)
        try context.save()

        for item in changedReminderItems {
            if item.deletedAt != nil {
                ReminderManager.shared.cancel(itemID: item.id)
            } else {
                try await ReminderManager.shared.sync(for: item)
            }
        }

        try await pushPendingChanges(client: client, context: context, userID: userID)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func merge(
        _ remoteItems: [TrackableItemRecord],
        userID: String,
        in context: ModelContext
    ) throws -> [TrackableItemEntity] {
        let localItems = try context.fetch(FetchDescriptor<TrackableItemEntity>())
        let remoteIDs = Set(remoteItems.map(\.id))
        var reminderChanges: [TrackableItemEntity] = []

        if !remoteItems.isEmpty {
            for local in localItems
            where local.isSampleData &&
                (local.syncUserID == nil || local.syncUserID == userID) &&
                !remoteIDs.contains(local.id) {
                context.delete(local)
            }
        }

        for remote in remoteItems {
            let local = localItems.first {
                $0.id == remote.id && ($0.syncUserID == nil || $0.syncUserID == userID)
            }
            let item = local ?? TrackableItemEntity(
                id: remote.id,
                title: remote.title,
                category: ItemCategory(rawValue: remote.category) ?? .habit,
                streak: remote.streak,
                recurrenceRule: remote.recurrenceRule,
                isDoneToday: remote.isDoneToday,
                focusMinutesTotal: remote.focusMinutesTotal,
                completionDates: remote.completionDates,
                targetNote: remote.targetNote,
                snoozedUntil: remote.snoozedUntil,
                reminderAt: remote.reminderAt,
                updatedAt: remote.updatedAt,
                deletedAt: remote.deletedAt,
                syncUserID: userID,
                needsSync: false
            )

            let decision = SyncMergePolicy.decision(
                localNeedsSync: local?.needsSync ?? false,
                localIsSample: local?.isSampleData ?? false,
                localUpdatedAt: local?.updatedAt ?? .distantPast,
                localDeletedAt: local?.deletedAt,
                remoteUpdatedAt: remote.updatedAt,
                remoteDeletedAt: remote.deletedAt
            )
            if let local, !decision.appliesRemote {
                local.syncUserID = userID
                continue
            }

            let reminderChanged = local == nil ||
                item.reminderAt != remote.reminderAt ||
                item.isDoneToday != remote.isDoneToday ||
                item.deletedAt != remote.deletedAt ||
                item.title != remote.title ||
                item.targetNote != remote.targetNote

            item.title = remote.title
            item.category = remote.category
            item.streak = remote.streak
            item.recurrenceRule = remote.recurrenceRule
            item.isDoneToday = remote.isDoneToday
            item.focusMinutesTotal = remote.focusMinutesTotal
            item.completionDates = remote.completionDates
            item.targetNote = remote.targetNote
            item.snoozedUntil = remote.snoozedUntil
            item.reminderAt = remote.reminderAt
            item.updatedAt = remote.updatedAt
            item.deletedAt = decision.deletedAt
            item.syncUserID = userID
            item.needsSync = false
            item.isSampleData = false
            if local == nil { context.insert(item) }
            if reminderChanged { reminderChanges.append(item) }
        }
        return reminderChanges
    }

    private func merge(
        _ remoteExpenses: [ExpenseRecord],
        userID: String,
        in context: ModelContext
    ) throws {
        let localExpenses = try context.fetch(FetchDescriptor<ExpenseEntity>())
        for remote in remoteExpenses {
            let local = localExpenses.first {
                $0.id == remote.id && ($0.syncUserID == nil || $0.syncUserID == userID)
            }
            let expense = local ?? ExpenseEntity(
                id: remote.id,
                amount: remote.amount,
                merchant: remote.merchant,
                category: ExpenseCategory(rawValue: remote.category) ?? .other,
                source: ExpenseSource(rawValue: remote.source) ?? .manual,
                createdAt: remote.createdAt,
                updatedAt: remote.updatedAt,
                deletedAt: remote.deletedAt,
                syncUserID: userID,
                needsSync: false
            )

            let decision = SyncMergePolicy.decision(
                localNeedsSync: local?.needsSync ?? false,
                localIsSample: false,
                localUpdatedAt: local?.updatedAt ?? .distantPast,
                localDeletedAt: local?.deletedAt,
                remoteUpdatedAt: remote.updatedAt,
                remoteDeletedAt: remote.deletedAt
            )
            if let local, !decision.appliesRemote {
                local.syncUserID = userID
                continue
            }

            expense.amount = remote.amount
            expense.merchant = remote.merchant
            expense.category = remote.category
            expense.source = remote.source
            expense.createdAt = remote.createdAt
            expense.updatedAt = remote.updatedAt
            expense.deletedAt = decision.deletedAt
            expense.syncUserID = userID
            expense.needsSync = false
            if local == nil { context.insert(expense) }
        }
    }

    private func merge(
        _ remoteChallenges: [ChallengeBriefRecord],
        userID: String,
        in context: ModelContext
    ) throws {
        guard let remote = remoteChallenges.first else { return }
        let candidates = try context.fetch(FetchDescriptor<ChallengeBrief>())
            .filter { $0.syncUserID == nil || $0.syncUserID == userID }
        let local = candidates.max { $0.updatedAt < $1.updatedAt }
        let challenge = local ?? ChallengeBrief(
            title: remote.title,
            constraintNote: remote.constraintNote,
            updatedAt: remote.updatedAt,
            deletedAt: remote.deletedAt,
            syncUserID: userID,
            needsSync: false
        )

        let decision = SyncMergePolicy.decision(
            localNeedsSync: local?.needsSync ?? false,
            localIsSample: local?.isSampleData ?? false,
            localUpdatedAt: local?.updatedAt ?? .distantPast,
            localDeletedAt: local?.deletedAt,
            remoteUpdatedAt: remote.updatedAt,
            remoteDeletedAt: remote.deletedAt
        )
        if let local, !decision.appliesRemote {
            local.syncUserID = userID
            return
        }

        challenge.title = remote.title
        challenge.constraintNote = remote.constraintNote
        challenge.updatedAt = remote.updatedAt
        challenge.deletedAt = decision.deletedAt
        challenge.syncUserID = userID
        challenge.needsSync = false
        challenge.isSampleData = false
        if local == nil { context.insert(challenge) }
    }

    private func pushPendingChanges(
        client: SupabaseClient,
        context: ModelContext,
        userID: UUID
    ) async throws {
        let userIDString = userID.uuidString
        let items = try context.fetch(FetchDescriptor<TrackableItemEntity>())
            .filter {
                $0.needsSync && ($0.syncUserID == nil || $0.syncUserID == userIDString)
            }
        let expenses = try context.fetch(FetchDescriptor<ExpenseEntity>())
            .filter {
                $0.needsSync && ($0.syncUserID == nil || $0.syncUserID == userIDString)
            }
        let challenges = try context.fetch(FetchDescriptor<ChallengeBrief>())
            .filter {
                $0.needsSync && ($0.syncUserID == nil || $0.syncUserID == userIDString)
            }

        items.forEach { $0.syncUserID = userIDString }
        expenses.forEach { $0.syncUserID = userIDString }
        challenges.forEach { $0.syncUserID = userIDString }
        try context.save()

        if !items.isEmpty {
            try await client
                .from("trackable_items")
                .upsert(items.map { TrackableItemRecord(item: $0, userID: userID) }, onConflict: "id")
                .execute()
            items.forEach {
                $0.needsSync = false
                $0.isSampleData = false
            }
        }
        if !expenses.isEmpty {
            try await client
                .from("expenses")
                .upsert(expenses.map { ExpenseRecord(expense: $0, userID: userID) }, onConflict: "id")
                .execute()
            expenses.forEach { $0.needsSync = false }
        }
        if let challenge = challenges.max(by: { $0.updatedAt < $1.updatedAt }) {
            try await client
                .from("challenge_briefs")
                .upsert(ChallengeBriefRecord(challenge: challenge, userID: userID), onConflict: "user_id")
                .execute()
            challenge.needsSync = false
            challenge.isSampleData = false
        }
        try context.save()
    }
}

private struct TrackableItemRecord: Codable {
    let id: UUID
    let userID: UUID
    let title: String
    let category: String
    let streak: Int
    let recurrenceRule: String
    let isDoneToday: Bool
    let focusMinutesTotal: Int
    let completionDates: String
    let targetNote: String
    let snoozedUntil: Date?
    let reminderAt: Date?
    let updatedAt: Date
    let deletedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case title
        case category
        case streak
        case recurrenceRule = "recurrence_rule"
        case isDoneToday = "is_done_today"
        case focusMinutesTotal = "focus_minutes_total"
        case completionDates = "completion_dates"
        case targetNote = "target_note"
        case snoozedUntil = "snoozed_until"
        case reminderAt = "reminder_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(item: TrackableItemEntity, userID: UUID) {
        id = item.id
        self.userID = userID
        title = item.title
        category = item.category
        streak = item.streak
        recurrenceRule = item.recurrenceRule
        isDoneToday = item.didCompleteToday
        focusMinutesTotal = item.focusMinutesTotal
        completionDates = item.completionDates
        targetNote = item.targetNote
        snoozedUntil = item.snoozedUntil
        reminderAt = item.reminderAt
        updatedAt = item.updatedAt
        deletedAt = item.deletedAt
    }
}

private struct ExpenseRecord: Codable {
    let id: UUID
    let userID: UUID
    let amount: Double
    let merchant: String
    let category: String
    let source: String
    let createdAt: Date
    let updatedAt: Date
    let deletedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case amount
        case merchant
        case category
        case source
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(expense: ExpenseEntity, userID: UUID) {
        id = expense.id
        self.userID = userID
        amount = expense.amount
        merchant = expense.merchant
        category = expense.category
        source = expense.source
        createdAt = expense.createdAt
        updatedAt = expense.updatedAt
        deletedAt = expense.deletedAt
    }
}

private struct ChallengeBriefRecord: Codable {
    let userID: UUID
    let title: String
    let constraintNote: String
    let updatedAt: Date
    let deletedAt: Date?

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case title
        case constraintNote = "constraint_note"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(challenge: ChallengeBrief, userID: UUID) {
        self.userID = userID
        title = challenge.title
        constraintNote = challenge.constraintNote
        updatedAt = challenge.updatedAt
        deletedAt = challenge.deletedAt
    }
}
