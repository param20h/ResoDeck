"use client";

import Link from "next/link";
import { FormEvent, useCallback, useEffect, useMemo, useState } from "react";
import type { Session } from "@supabase/supabase-js";
import { getSupabase } from "@/lib/supabase";
import {
  AppTab,
  CATEGORIES,
  ChallengeBrief,
  Expense,
  starterBrief,
  starterExpenses,
  starterItems,
  TrackableItem,
} from "@/lib/types";

type Modal = "item" | "expense" | null;
type BudgetMap = Record<string, number>;
type SyncTable = "trackable_items" | "expenses" | "challenge_briefs";
type PendingMutation = { key: string; table: SyncTable; row: object };
const LOCAL_KEY = "resodeck-local-v1";
const BUDGET_KEY = "resodeck-budgets-v1";
const SYNC_QUEUE_KEY = "resodeck-sync-queue-v1";
const tabs: AppTab[] = ["Today", "Spending", "Focus & Insights", "Settings"];

function money(value: number) {
  return new Intl.NumberFormat("en-IN", { style: "currency", currency: "INR" }).format(value);
}

function displayDate() {
  return new Intl.DateTimeFormat("en-US", { weekday: "long", month: "long", day: "numeric" }).format(new Date());
}

function makeId() {
  if (typeof crypto !== "undefined" && "randomUUID" in crypto) return crypto.randomUUID();
  return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, (digit) => {
    const value = Math.floor(Math.random() * 16);
    return (digit === "x" ? value : (value & 0x3) | 0x8).toString(16);
  });
}

function dateKey(date = new Date()) {
  const pad = (value: number) => String(value).padStart(2, "0");
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

function isScheduledToday(rule: string) {
  const day = ((new Date().getDay() + 6) % 7) + 1;
  if (rule === "daily") return true;
  if (rule === "weekdays") return day <= 5;
  if (rule.startsWith("weekly:")) return Number(rule.slice(7)) === day;
  if (rule.startsWith("custom:")) return rule.slice(7).split(",").map(Number).includes(day);
  return true;
}

function completedToday(item: TrackableItem, today = dateKey()) {
  return item.completion_dates.split(",").includes(today) ||
    (item.is_done_today && dateKey(new Date(item.updated_at)) === today);
}

function mergeByTimestamp<T extends { id: string; updated_at: string }>(local: T[], remote: T[]) {
  const merged = new Map(local.map((row) => [row.id, row]));
  for (const row of remote) {
    const localRow = merged.get(row.id);
    if (!localRow || Date.parse(row.updated_at) >= Date.parse(localRow.updated_at)) merged.set(row.id, row);
  }
  const result: T[] = [];
  merged.forEach((value) => result.push(value));
  return result;
}

function Icon({ children }: { children: string }) {
  return <span aria-hidden="true" className="icon-glyph">{children}</span>;
}

function AuthDialog({
  onClose,
  session,
  onSession,
}: {
  onClose: () => void;
  session: Session | null;
  onSession: (value: Session | null) => void;
}) {
  const supabase = getSupabase();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [mode, setMode] = useState<"password" | "otp">("password");
  const [creating, setCreating] = useState(false);
  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!supabase) return;
    setBusy(true);
    setMessage("");
    const basePath = process.env.NEXT_PUBLIC_BASE_PATH ?? "";
    const emailRedirectTo = `${window.location.origin}${basePath}/app/`;
    const result = mode === "otp"
      ? await supabase.auth.signInWithOtp({ email, options: { emailRedirectTo } })
      : creating
        ? await supabase.auth.signUp({ email, password, options: { emailRedirectTo } })
        : await supabase.auth.signInWithPassword({ email, password });
    setBusy(false);
    if (result.error) {
      setMessage(result.error.message);
    } else if (result.data.session) {
      onSession(result.data.session);
      setMessage("You’re signed in. Your deck is ready.");
    } else {
      setMessage(mode === "otp" ? "Check your inbox for your sign-in link." : "Check your inbox to finish creating your account.");
    }
  }

  async function signOut() {
    await supabase?.auth.signOut();
    onSession(null);
    setMessage("You’ve signed out. Your local deck is still here.");
  }

  return (
    <div className="dialog-scrim" role="presentation" onMouseDown={(event) => { if (event.target === event.currentTarget) onClose(); }}>
      <section className="auth-dialog" role="dialog" aria-modal="true" aria-labelledby="auth-title">
        <button className="dialog-close" onClick={onClose} aria-label="Close sign in window">×</button>
        <span className="eyebrow"><span className="eyebrow-dot" /> Your space, kept yours</span>
        <h2 id="auth-title">{session ? "Your account" : "Welcome back."}</h2>
        {session ? (
          <div className="auth-active">
            <p>Signed in as <strong>{session.user.email}</strong></p>
            <button type="button" className="button button-outline" onClick={signOut}>Sign out <span className="button-arrow">↗</span></button>
          </div>
        ) : !supabase ? (
          <div className="config-note">
            <p>ResoDeck is ready to use locally. Add your Supabase project details to connect an account and sync across devices.</p>
            <code>NEXT_PUBLIC_SUPABASE_URL<br />NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY</code>
          </div>
        ) : (
          <>
            <div className="auth-modes" role="group" aria-label="Sign in method">
              <button className={mode === "password" ? "selected" : ""} onClick={() => setMode("password")}>Password</button>
              <button className={mode === "otp" ? "selected" : ""} onClick={() => setMode("otp")}>Email link</button>
            </div>
            <form className="stack-form" onSubmit={submit}>
              <label>Email address<input type="email" autoComplete="email" required value={email} onChange={(event) => setEmail(event.target.value)} placeholder="you@example.com" /></label>
              {mode === "password" && <label>Password<input type="password" autoComplete={creating ? "new-password" : "current-password"} required minLength={6} value={password} onChange={(event) => setPassword(event.target.value)} placeholder="At least 6 characters" /></label>}
              <button className="button button-dark form-submit" disabled={busy}>{busy ? "One moment…" : mode === "otp" ? "Send me a sign-in link" : creating ? "Create your account" : "Sign in"} <span className="button-arrow">↗</span></button>
            </form>
            {mode === "password" && <button className="text-button account-switch" onClick={() => setCreating(!creating)}>{creating ? "Already have an account? Sign in" : "New here? Create an account"}</button>}
          </>
        )}
        {message && <p role="status" className="form-message">{message}</p>}
      </section>
    </div>
  );
}

export default function AppPage() {
  const [tab, setTab] = useState<AppTab>("Today");
  const [items, setItems] = useState<TrackableItem[]>(starterItems);
  const [expenses, setExpenses] = useState<Expense[]>(starterExpenses);
  const [brief, setBrief] = useState<ChallengeBrief>(starterBrief);
  const [budgets, setBudgets] = useState<BudgetMap>({ Food: 180, Coffee: 45, Home: 250, Other: 100 });
  const [session, setSession] = useState<Session | null>(null);
  const [pendingWrites, setPendingWrites] = useState<PendingMutation[]>([]);
  const [isOnline, setIsOnline] = useState(true);
  const [modal, setModal] = useState<Modal>(null);
  const [editingItem, setEditingItem] = useState<TrackableItem | null>(null);
  const [editingExpense, setEditingExpense] = useState<Expense | null>(null);
  const [authOpen, setAuthOpen] = useState(false);
  const [toast, setToast] = useState("");
  const [ready, setReady] = useState(false);
  const [filter, setFilter] = useState("Today");
  const [searchText, setSearchText] = useState("");
  const [quickAddText, setQuickAddText] = useState("");
  const [itemName, setItemName] = useState("");
  const [itemCategory, setItemCategory] = useState(CATEGORIES[0]);
  const [itemNote, setItemNote] = useState("");
  const [expenseName, setExpenseName] = useState("");
  const [expenseAmount, setExpenseAmount] = useState("");
  const [expenseCategory, setExpenseCategory] = useState("Food");
  const [briefTitle, setBriefTitle] = useState(starterBrief.title);
  const [briefConstraint, setBriefConstraint] = useState(starterBrief.constraint_note);
  const [theme, setTheme] = useState<"system" | "light" | "dark">("system");
  const [systemDark, setSystemDark] = useState(false);
  const [focusMinutes, setFocusMinutes] = useState(25);
  const [focusSeconds, setFocusSeconds] = useState(25 * 60);
  const [focusRunning, setFocusRunning] = useState(false);
  const [focusItemId, setFocusItemId] = useState("");
  const [itemRecurrence, setItemRecurrence] = useState("daily");
  const [expenseCategoryFilter, setExpenseCategoryFilter] = useState("All");
  const [expensePeriodFilter, setExpensePeriodFilter] = useState("Month");
  const supabase = getSupabase();

  const notify = useCallback((message: string) => {
    setToast(message);
    window.setTimeout(() => setToast(""), 3200);
  }, []);

  useEffect(() => {
    try {
      const saved = window.localStorage.getItem(LOCAL_KEY);
      if (saved) {
        const data = JSON.parse(saved) as { items?: TrackableItem[]; expenses?: Expense[]; brief?: ChallengeBrief };
        if (data.items) setItems(data.items);
        if (data.expenses) setExpenses(data.expenses);
        if (data.brief) {
          setBrief(data.brief);
          setBriefTitle(data.brief.deleted_at ? "" : data.brief.title);
          setBriefConstraint(data.brief.deleted_at ? "" : data.brief.constraint_note);
        }
      }
      const savedBudgets = window.localStorage.getItem(BUDGET_KEY);
      if (savedBudgets) setBudgets((current) => ({ ...current, ...JSON.parse(savedBudgets) as BudgetMap }));
      const savedQueue = window.localStorage.getItem(SYNC_QUEUE_KEY);
      if (savedQueue) setPendingWrites(JSON.parse(savedQueue) as PendingMutation[]);
      const savedTheme = window.localStorage.getItem("resodeck-theme");
      if (savedTheme === "light" || savedTheme === "dark") setTheme(savedTheme);
    } catch { /* Start with the sample deck if local storage is unavailable. */ }
    setReady(true);
  }, []);

  useEffect(() => {
    if (ready) {
      window.localStorage.setItem(LOCAL_KEY, JSON.stringify({ items, expenses, brief }));
      window.localStorage.setItem(BUDGET_KEY, JSON.stringify(budgets));
      window.localStorage.setItem(SYNC_QUEUE_KEY, JSON.stringify(pendingWrites));
    }
  }, [items, expenses, brief, budgets, pendingWrites, ready]);

  useEffect(() => {
    const media = window.matchMedia("(prefers-color-scheme: dark)");
    const applyTheme = () => {
      const prefersDark = media.matches;
      setSystemDark(prefersDark);
      document.documentElement.dataset.theme = theme === "system" ? (prefersDark ? "dark" : "light") : theme;
    };
    applyTheme();
    media.addEventListener("change", applyTheme);
    window.localStorage.setItem("resodeck-theme", theme);
    return () => media.removeEventListener("change", applyTheme);
  }, [theme]);

  useEffect(() => {
    if (!supabase) return;
    let active = true;
    supabase.auth.getSession().then(({ data }) => { if (active) setSession(data.session); });
    const { data: listener } = supabase.auth.onAuthStateChange((_event, nextSession) => setSession(nextSession));
    return () => { active = false; listener.subscription.unsubscribe(); };
  }, [supabase]);

  const refreshRemote = useCallback(async () => {
    if (!supabase || !session) return;
    const [itemResult, expenseResult, briefResult] = await Promise.all([
      supabase.from("trackable_items").select("*").order("updated_at", { ascending: false }),
      supabase.from("expenses").select("*").order("created_at", { ascending: false }),
      supabase.from("challenge_briefs").select("*").is("deleted_at", null).maybeSingle(),
    ]);
    if (itemResult.error || expenseResult.error || briefResult.error) {
      notify("Couldn’t load your synced deck. Showing what’s saved on this device.");
      return;
    }
    setItems((current) => mergeByTimestamp(current, (itemResult.data ?? []) as TrackableItem[]));
    setExpenses((current) => mergeByTimestamp(current, (expenseResult.data ?? []) as Expense[]));
    if (briefResult.data) {
      const nextBrief = briefResult.data as ChallengeBrief;
      setBrief(nextBrief);
      setBriefTitle(nextBrief.title);
      setBriefConstraint(nextBrief.constraint_note);
    } else {
      const emptyBrief = { ...starterBrief, title: "", constraint_note: "" };
      setBrief(emptyBrief);
      setBriefTitle("");
      setBriefConstraint("");
    }
  }, [supabase, session, notify]);

  useEffect(() => {
    if (!supabase || !session) return;
    void refreshRemote();
    const channel = supabase.channel(`resodeck-${session.user.id}`)
      .on("postgres_changes", { event: "*", schema: "public", table: "trackable_items" }, () => { void refreshRemote(); })
      .on("postgres_changes", { event: "*", schema: "public", table: "expenses" }, () => { void refreshRemote(); })
      .on("postgres_changes", { event: "*", schema: "public", table: "challenge_briefs" }, () => { void refreshRemote(); })
      .subscribe();
    return () => { void supabase.removeChannel(channel); };
  }, [supabase, session, refreshRemote]);

  const queueMutation = useCallback((table: SyncTable, row: object) => {
    const values = row as { id?: string; updated_at?: string };
    const identity = table === "challenge_briefs" ? "challenge" : String(values.id ?? "");
    if (table !== "challenge_briefs" && !/^[0-9a-f]{8}-[0-9a-f-]{27}$/i.test(identity)) return;
    const key = `${table}:${identity}:${String(values.updated_at ?? Date.now())}`;
    setPendingWrites((current) => [
      ...current.filter((entry) => !entry.key.startsWith(`${table}:${identity}:`)),
      { key, table, row },
    ]);
  }, []);

  const flushPending = useCallback(async () => {
    if (!supabase || !session || !navigator.onLine || pendingWrites.length === 0) return;
    const written = new Set<string>();
    for (const mutation of pendingWrites) {
      const { error } = await supabase
        .from(mutation.table)
        .upsert(
          { ...mutation.row, user_id: session.user.id },
          { onConflict: mutation.table === "challenge_briefs" ? "user_id" : "id" }
        );
      if (error) {
        notify(`Sync is waiting for a connection: ${error.message}`);
        break;
      }
      written.add(mutation.key);
    }
    if (written.size > 0) {
      setPendingWrites((current) => current.filter((entry) => !written.has(entry.key)));
    }
  }, [supabase, session, pendingWrites, notify]);

  useEffect(() => {
    const handleOnline = () => { setIsOnline(true); void flushPending(); };
    const handleOffline = () => setIsOnline(false);
    const handleVisibility = () => {
      if (document.visibilityState === "visible") void flushPending();
    };
    window.addEventListener("online", handleOnline);
    window.addEventListener("offline", handleOffline);
    document.addEventListener("visibilitychange", handleVisibility);
    setIsOnline(navigator.onLine);
    void flushPending();
    return () => {
      window.removeEventListener("online", handleOnline);
      window.removeEventListener("offline", handleOffline);
      document.removeEventListener("visibilitychange", handleVisibility);
    };
  }, [flushPending]);

  const activeItems = items.filter((item) => !item.deleted_at);
  const activeExpenses = expenses.filter((expense) => !expense.deleted_at);
  const todayKey = dateKey();
  const shownItems = useMemo(() => activeItems.filter((item) => {
    const done = completedToday(item, todayKey);
    const snoozed = item.snoozed_until !== null && Date.parse(item.snoozed_until) > Date.now();
    const matchesStatus = filter === "Today"
      ? !snoozed && isScheduledToday(item.recurrence_rule)
      : filter === "Active"
        ? !done && !snoozed && isScheduledToday(item.recurrence_rule)
        : filter === "Done" ? done : snoozed;
    const matchesSearch = `${item.title} ${item.target_note} ${item.category}`.toLowerCase().includes(searchText.toLowerCase());
    return matchesStatus && matchesSearch;
  }), [activeItems, filter, searchText, todayKey]);
  const doneCount = activeItems.filter((item) => completedToday(item, todayKey)).length;
  const thisMonthExpenses = activeExpenses.filter((expense) => {
    const date = new Date(expense.created_at);
    const now = new Date();
    return date.getMonth() === now.getMonth() && date.getFullYear() === now.getFullYear();
  });
  const monthSpent = thisMonthExpenses.reduce((sum, expense) => sum + Number(expense.amount), 0);
  const visibleExpenses = activeExpenses.filter((expense) => {
    const categoryMatches = expenseCategoryFilter === "All" || expense.category === expenseCategoryFilter;
    const date = new Date(expense.created_at);
    const now = new Date();
    const dateMatches = expensePeriodFilter === "All" ||
      (expensePeriodFilter === "Month"
        ? date.getMonth() === now.getMonth() && date.getFullYear() === now.getFullYear()
        : date.getTime() <= now.getTime() && now.getTime() - date.getTime() <= 7 * 24 * 60 * 60 * 1000);
    return categoryMatches && dateMatches;
  });
  const dailyGreeting = new Intl.DateTimeFormat("en", { hour: "numeric" }).format(new Date()).includes("PM") ? "Give the evening a little room." : "A new page, whenever you’re ready.";

  useEffect(() => {
    if (!focusRunning) return;
    const timer = window.setInterval(() => setFocusSeconds((current) => Math.max(0, current - 1)), 1000);
    return () => window.clearInterval(timer);
  }, [focusRunning]);

  useEffect(() => {
    if (!focusRunning || focusSeconds !== 0) return;
    setFocusRunning(false);
    const selected = activeItems.find((item) => item.id === focusItemId) ?? activeItems[0];
    if (!selected) return;
    const alreadyDone = selected.completion_dates.split(",").includes(todayKey);
    const completionKeys = selected.completion_dates.split(",").filter(Boolean);
    const updated = {
      ...selected,
      focus_minutes_total: selected.focus_minutes_total + focusMinutes,
      completion_dates: alreadyDone || completionKeys.includes(todayKey) ? completionKeys.join(",") : [...completionKeys, todayKey].join(","),
      is_done_today: true,
      streak: alreadyDone ? selected.streak : selected.streak + 1,
      updated_at: new Date().toISOString(),
    };
    setItems((current) => current.map((item) => item.id === selected.id ? updated : item));
    queueMutation("trackable_items", updated);
  }, [focusRunning, focusSeconds, activeItems, focusItemId, focusMinutes, todayKey, queueMutation]);

  function toggleDone(item: TrackableItem) {
    const done = !(item.completion_dates.split(",").includes(todayKey) ||
      (item.is_done_today && dateKey(new Date(item.updated_at)) === todayKey));
    const completionKeys = item.completion_dates.split(",").filter(Boolean);
    const completionDates = done
      ? (completionKeys.includes(todayKey) ? completionKeys : [...completionKeys, todayKey]).join(",")
      : completionKeys.filter((key) => key !== todayKey).join(",");
    const updated = {
      ...item,
      is_done_today: done,
      completion_dates: completionDates,
      streak: done ? item.streak + 1 : Math.max(0, item.streak - 1),
      updated_at: new Date().toISOString(),
    };
    setItems((current) => current.map((entry) => entry.id === item.id ? updated : entry));
    queueMutation("trackable_items", updated);
  }

  function removeItem(item: TrackableItem) {
    const now = new Date().toISOString();
    const deleted = { ...item, deleted_at: now, updated_at: now };
    setItems((current) => current.map((entry) => entry.id === item.id ? deleted : entry));
    queueMutation("trackable_items", deleted);
  }

  function removeExpense(expense: Expense) {
    const now = new Date().toISOString();
    const deleted = { ...expense, deleted_at: now, updated_at: now };
    setExpenses((current) => current.map((entry) => entry.id === expense.id ? deleted : entry));
    queueMutation("expenses", deleted);
  }

  function editItem(item: TrackableItem) {
    setEditingItem(item);
    setItemName(item.title);
    setItemCategory(item.category);
    setItemNote(item.target_note);
    setItemRecurrence(item.recurrence_rule);
    setModal("item");
  }

  function editExpense(expense: Expense) {
    setEditingExpense(expense);
    setExpenseName(expense.merchant);
    setExpenseAmount(String(expense.amount));
    setExpenseCategory(expense.category);
    setModal("expense");
  }

  async function createItem(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const now = new Date().toISOString();
    if (editingItem) {
      const updated = { ...editingItem, title: itemName.trim(), category: itemCategory, recurrence_rule: itemRecurrence, target_note: itemNote.trim(), updated_at: now };
      setItems((current) => current.map((entry) => entry.id === editingItem.id ? updated : entry));
      setEditingItem(null); setItemName(""); setItemNote(""); setModal(null);
      queueMutation("trackable_items", updated);
      return;
    }
    const item: TrackableItem = { id: makeId(), title: itemName.trim(), category: itemCategory, streak: 0, recurrence_rule: itemRecurrence, is_done_today: false, focus_minutes_total: 0, completion_dates: "", target_note: itemNote.trim(), snoozed_until: null, reminder_at: null, updated_at: now, deleted_at: null };
    setItems((current) => [item, ...current]);
    setItemName(""); setItemNote(""); setModal(null);
    setItemRecurrence("daily");
    queueMutation("trackable_items", item);
  }

  async function createExpense(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const now = new Date().toISOString();
    if (editingExpense) {
      const updated = { ...editingExpense, merchant: expenseName.trim(), amount: Number(expenseAmount), category: expenseCategory, updated_at: now };
      setExpenses((current) => current.map((entry) => entry.id === editingExpense.id ? updated : entry));
      setEditingExpense(null); setExpenseName(""); setExpenseAmount(""); setModal(null);
      queueMutation("expenses", updated);
      return;
    }
    const expense: Expense = { id: makeId(), amount: Number(expenseAmount), merchant: expenseName.trim(), category: expenseCategory, source: "manual", created_at: now, updated_at: now, deleted_at: null };
    setExpenses((current) => [expense, ...current]);
    setExpenseName(""); setExpenseAmount(""); setModal(null);
    queueMutation("expenses", expense);
  }

  function saveBrief(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const nextBrief: ChallengeBrief = { ...brief, title: briefTitle, constraint_note: briefConstraint, updated_at: new Date().toISOString(), deleted_at: null };
    setBrief(nextBrief);
    queueMutation("challenge_briefs", nextBrief);
    notify("Your focus brief is saved.");
  }

  function deleteBrief() {
    const now = new Date().toISOString();
    const deleted = { ...brief, title: "", constraint_note: "", updated_at: now, deleted_at: now };
    setBrief(deleted);
    setBriefTitle("");
    setBriefConstraint("");
    queueMutation("challenge_briefs", deleted);
    notify("Your focus brief was cleared.");
  }

  function snoozeItem(item: TrackableItem) {
    const updated = {
      ...item,
      snoozed_until: new Date(Date.now() + 4 * 60 * 60 * 1000).toISOString(),
      updated_at: new Date().toISOString(),
    };
    setItems((current) => current.map((entry) => entry.id === item.id ? updated : entry));
    queueMutation("trackable_items", updated);
  }

  function quickAdd(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const raw = quickAddText.trim();
    if (!raw) return;
    const category = /\b(pack|buy|charger|keys|wallet)\b/i.test(raw) ? "item"
      : /\b(ship|launch|finish|goal|by\s+(today|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday))\b/i.test(raw) ? "goal"
        : "habit";
    const title = raw
      .replace(/\b(?:by\s+)?(?:today|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b/gi, "")
      .replace(/\b\d+\s?(?:m|min|mins|hr|hrs|h|pages|problems)\b/gi, "")
      .replace(/\bat\s+\d{1,2}(?::\d{2})?\s?(?:am|pm)\b/gi, "")
      .replace(/\s+/g, " ")
      .trim();
    if (!title) return;
    const now = new Date().toISOString();
    const item: TrackableItem = {
      id: makeId(),
      title,
      category,
      streak: 0,
      recurrence_rule: "daily",
      is_done_today: false,
      focus_minutes_total: 0,
      completion_dates: "",
      target_note: raw === title ? "" : raw.slice(title.length).trim(),
      snoozed_until: null,
      reminder_at: null,
      updated_at: now,
      deleted_at: null,
    };
    setItems((current) => [item, ...current]);
    setQuickAddText("");
    queueMutation("trackable_items", item);
  }

  function updateBudget(category: string, amount: string) {
    setBudgets((current) => ({ ...current, [category]: Number(amount) || 0 }));
  }

  function exportData(format: "json" | "csv") {
    let content: string;
    let type: string;
    if (format === "json") {
      content = JSON.stringify({ exported_at: new Date().toISOString(), trackable_items: items, expenses, challenge_brief: brief, category_budgets: budgets }, null, 2);
      type = "application/json";
    } else {
      const columns = ["kind", "id", "title", "category", "streak", "recurrence_rule", "is_done_today", "focus_minutes_total", "completion_dates", "target_note", "snoozed_until", "reminder_at", "amount", "merchant", "source", "created_at", "constraint_note", "updated_at", "deleted_at"];
      const quote = (value: unknown) => `"${String(value ?? "").replaceAll('"', '""')}"`;
      const itemRows = items.map((item) => ["item", item.id, item.title, item.category, item.streak, item.recurrence_rule, item.is_done_today, item.focus_minutes_total, item.completion_dates, item.target_note, item.snoozed_until, item.reminder_at, "", "", "", "", "", item.updated_at, item.deleted_at]);
      const expenseRows = expenses.map((expense) => ["expense", expense.id, "", expense.category, "", "", "", "", "", "", "", "", expense.amount, expense.merchant, expense.source, expense.created_at, "", expense.updated_at, expense.deleted_at]);
      const briefRow = [["challenge", "", brief.title, "", "", "", "", "", "", "", "", "", "", "", "", "", brief.constraint_note, brief.updated_at, brief.deleted_at]];
      content = [columns.map(quote).join(","), ...[...itemRows, ...expenseRows, ...briefRow].map((row) => row.map(quote).join(","))].join("\n");
      type = "text/csv";
    }
    const url = URL.createObjectURL(new Blob([content], { type }));
    const link = document.createElement("a");
    link.href = url; link.download = `resodeck-${format === "csv" ? "spending" : "backup"}.${format}`; link.click();
    URL.revokeObjectURL(url);
    notify(`${format.toUpperCase()} export is ready.`);
  }

  const categoryTotals = activeExpenses.reduce<Record<string, number>>((totals, expense) => {
    totals[expense.category] = (totals[expense.category] ?? 0) + Number(expense.amount);
    return totals;
  }, {});
  const maxCategory = Math.max(1, ...Object.values(categoryTotals));

  return (
    <main className="app-shell" data-theme={theme === "system" ? (systemDark ? "dark" : "light") : theme}>
      <aside className="app-sidebar">
        <Link href="/" className="brand"><span className="brand-mark">r.</span> resodeck</Link>
        <div className="sidebar-label">YOUR DECK</div>
        <nav className="side-nav" aria-label="Your deck">
          {tabs.map((name, index) => (
            <button key={name} onClick={() => setTab(name)} className={`side-link ${tab === name ? "active" : ""}`} aria-current={tab === name ? "page" : undefined}>
              <Icon>{["◷", "◌", "✳", "⚙"][index]}</Icon><span>{name}</span>{name === "Today" && <span className="nav-count">{doneCount}/{items.length}</span>}
            </button>
          ))}
        </nav>
        <div className="sidebar-spacer" />
        <div className="sidebar-quote"><span className="quote-mark">“</span><p>You don’t have to see the whole staircase. Just take the first step.</p><small>— MARTIN LUTHER KING JR.</small></div>
        <button className="profile-link" onClick={() => setAuthOpen(true)}><span className="profile-avatar">{session?.user.email?.slice(0, 1).toUpperCase() ?? "Y"}</span><span><strong>{session?.user.email?.split("@")[0] ?? "Your space"}</strong><small>{session ? "Synced account" : "Saved on this device"}</small></span><span className="profile-more">···</span></button>
      </aside>

      <section className="app-main">
        <header className="app-topbar">
          <div className="mobile-brand"><Link href="/" className="brand"><span className="brand-mark">r.</span> resodeck</Link></div>
          <span className="top-date">{displayDate()}</span>
          <div className="top-actions">
            <span className={`sync-status ${session && isOnline && pendingWrites.length === 0 ? "is-synced" : ""}`}><span />{!session ? "Local mode" : pendingWrites.length ? `Offline queue: ${pendingWrites.length}` : isOnline ? "Synced" : "Offline"}</span>
            <button className="theme-toggle" onClick={() => setTheme(theme === "system" ? "light" : theme === "light" ? "dark" : "system")} aria-label={`Theme: ${theme}. Change appearance`}><span>{theme === "dark" ? "☼" : theme === "light" ? "☾" : "◐"}</span></button>
            <button className="account-button" onClick={() => setAuthOpen(true)}>{session ? "Account" : "Sign in"} <span aria-hidden="true">↗</span></button>
          </div>
        </header>

        <div className="content-wrap">
          {tab === "Today" && <>
            <section className="today-heading">
              <div><span className="eyebrow"><span className="eyebrow-dot" /> {displayDate()}</span><h1>{dailyGreeting}</h1><p>One small thing at a time. You&apos;re doing just fine.</p></div>
              <div className="today-progress"><div className="progress-ring" style={{ "--progress": activeItems.length ? `${doneCount / activeItems.length * 100}%` : "0%" } as React.CSSProperties}><span>{doneCount}<small>of {activeItems.length}</small></span></div><small>little wins<br />today</small></div>
            </section>
            <div className="today-grid">
              <section className="bezel habit-panel">
                <div className="panel-head"><div><span className="eyebrow">YOUR EVERYDAY</span><h2>Habits in motion</h2></div><button className="icon-button" aria-label="Add a habit" onClick={() => setModal("item")}>＋</button></div>
                <div className="filter-row" aria-label="Filter habits">
                  {["Today", "Active", "Done", "Snoozed"].map((status) => <button key={status} className={filter === status ? "filter-chip selected" : "filter-chip"} onClick={() => setFilter(status)}>{status}</button>)}
                </div>
                <input className="item-search" value={searchText} onChange={(event) => setSearchText(event.target.value)} placeholder="Search habits, goals, items" aria-label="Search habits, goals, and items" />
                <form className="quick-add-form" onSubmit={quickAdd}>
                  <input value={quickAddText} onChange={(event) => setQuickAddText(event.target.value)} placeholder="Quick add: Read 20 pages tomorrow at 7pm" aria-label="Describe an item to quick add" />
                  <button type="submit" className="button button-dark">Add <span className="button-arrow">↗</span></button>
                </form>
                <div className="habit-list">
                  {shownItems.length === 0 ? <div className="empty-state"><span>✳</span><p>Nothing on this list just yet.</p><button className="text-button" onClick={() => setModal("item")}>Add your first habit</button></div> : shownItems.map((item) => (
                    <article key={item.id} className={`habit-row ${completedToday(item, todayKey) ? "completed" : ""}`}>
                      <button className="habit-check" onClick={() => toggleDone(item)} aria-label={`${completedToday(item, todayKey) ? "Mark incomplete" : "Mark complete"}: ${item.title}`} aria-pressed={completedToday(item, todayKey)}>{completedToday(item, todayKey) ? "✓" : ""}</button>
                      <div className="habit-copy"><strong>{item.title}</strong><small>{item.target_note || item.category}</small></div>
                      <span className="streak-pill">✦ {item.streak} day{item.streak === 1 ? "" : "s"}</span>
                      {!completedToday(item, todayKey) && <button className="row-edit" onClick={() => snoozeItem(item)} aria-label={`Snooze ${item.title} for four hours`}>◷</button>}
                      <button className="row-edit" onClick={() => editItem(item)} aria-label={`Edit ${item.title}`}>✎</button>
                      <button className="row-delete" onClick={() => removeItem(item)} aria-label={`Remove ${item.title}`}>×</button>
                    </article>
                  ))}
                </div>
                <button className="add-inline" onClick={() => setModal("item")}><span>＋</span> Add a little intention</button>
              </section>
              <div className="today-aside">
                <section className="focus-card">
                  <div className="focus-card-top"><span className="eyebrow">A THOUGHT TO CARRY</span><span className="focus-spark">✳</span></div>
                  <p>{brief.deleted_at ? "" : brief.title}</p><small>{brief.deleted_at ? "" : brief.constraint_note}</small>
                  <button className="focus-link" onClick={() => setTab("Focus & Insights")}>Visit your focus <span>↗</span></button>
                </section>
                <section className="spend-mini bezel">
                  <div className="mini-head"><span className="eyebrow">SPENDING THIS MONTH</span><span className="mini-icon">◌</span></div>
                  <strong>{money(monthSpent)}</strong><p>Small awareness, no judgment.</p>
                  <div className="mini-meter"><span style={{ width: `${Math.min(100, monthSpent / Math.max(1, Object.values(budgets).reduce((a, b) => a + b, 0)) * 100)}%` }} /></div>
                  <button onClick={() => setTab("Spending")}>See spending <span>↗</span></button>
                </section>
                <div className="daily-note"><span>✦</span><p>{dailyGreeting} There&apos;s no perfect pace.</p></div>
              </div>
            </div>
          </>}

          {tab === "Spending" && <section className="section-page">
            <div className="page-heading"><div><span className="eyebrow"><span className="eyebrow-dot" /> A little clarity</span><h1>Spending, <em>softly.</em></h1><p>Notice the patterns. Keep the judgment out of it.</p></div><button className="button button-dark" onClick={() => setModal("expense")}>Add an expense <span className="button-arrow">＋</span></button></div>
            <div className="spending-overview">
              <section className="spending-total"><span className="eyebrow">SO FAR THIS MONTH</span><strong>{money(monthSpent)}</strong><p>{thisMonthExpenses.length} little {thisMonthExpenses.length === 1 ? "moment" : "moments"} recorded</p><div className="spend-wave"><span /><span /><span /><span /><span /><span /><span /><span /><span /><span /><span /><span /></div></section>
              <section className="bezel budget-overview"><div className="panel-head"><div><span className="eyebrow">YOUR CATEGORY LIMITS</span><h2>A soft boundary</h2></div><span className="budget-total">{money(Object.values(budgets).reduce((sum, value) => sum + value, 0))}<small> / month</small></span></div>
                {Object.entries(budgets).map(([category, amount]) => { const spent = categoryTotals[category] ?? 0; const percent = amount > 0 ? Math.min(100, spent / amount * 100) : 0; return <div className="budget-line" key={category}><div><strong>{category}</strong><span>{money(spent)} <small>of {money(amount)}</small></span></div><div className="budget-track"><span style={{ width: `${percent}%` }} /></div></div>; })}
                <p className="budget-footnote">These personal limits stay on this device.</p>
              </section>
            </div>
            <section className="bezel expense-panel"><div className="panel-head"><div><span className="eyebrow">YOUR RECENT SPENDING</span><h2>Every little thing</h2></div><button className="text-button" onClick={() => exportData("csv")}>Export CSV <span>↗</span></button></div>
              <div className="expense-filters"><select aria-label="Filter expenses by category" value={expenseCategoryFilter} onChange={(event) => setExpenseCategoryFilter(event.target.value)}>{["All", "Food", "Transport", "Fitness", "Tech", "Other"].map((category) => <option key={category}>{category}</option>)}</select><select aria-label="Filter expenses by date" value={expensePeriodFilter} onChange={(event) => setExpensePeriodFilter(event.target.value)}><option>Month</option><option>Week</option><option>All</option></select></div>
              {visibleExpenses.length ? <div className="expense-list">{visibleExpenses.map((expense) => <article className="expense-row" key={expense.id}><span className="expense-coin">{expense.category.slice(0, 1)}</span><div><strong>{expense.merchant}</strong><small>{expense.category} · {new Date(expense.created_at).toLocaleDateString(undefined, { month: "short", day: "numeric" })}</small></div><strong className="expense-amount">−{money(Number(expense.amount))}</strong><button className="row-edit" onClick={() => editExpense(expense)} aria-label={`Edit expense for ${expense.merchant}`}>✎</button><button className="row-delete" onClick={() => removeExpense(expense)} aria-label={`Remove expense for ${expense.merchant}`}>×</button></article>)}</div> : <div className="empty-state"><span>◌</span><p>Your spending notes will find a home here.</p><button className="text-button" onClick={() => setModal("expense")}>Add an expense</button></div>}
            </section>
          </section>}

          {tab === "Focus & Insights" && <section className="section-page">
            <div className="page-heading"><div><span className="eyebrow"><span className="eyebrow-dot" /> Take a breath</span><h1>Find your <em>focus.</em></h1><p>A small reminder of what you want to make room for.</p></div></div>
            <section className="bezel focus-timer-panel">
              <span className="eyebrow">POMODORO · FOCUS ON A HABIT OR GOAL</span>
              <div className="focus-timer-controls">
                <select aria-label="Focus item" value={focusItemId || activeItems[0]?.id || ""} onChange={(event) => setFocusItemId(event.target.value)} disabled={focusRunning}>
                  {activeItems.filter((item) => item.category === "habit" || item.category === "goal").map((item) => <option key={item.id} value={item.id}>{item.title}</option>)}
                </select>
                <label>Minutes<input type="number" min="5" max="90" step="5" value={focusMinutes} disabled={focusRunning} onChange={(event) => { const value = Number(event.target.value); setFocusMinutes(value); setFocusSeconds(value * 60); }} /></label>
                <strong className="focus-clock">{`${String(Math.floor(focusSeconds / 60)).padStart(2, "0")}:${String(focusSeconds % 60).padStart(2, "0")}`}</strong>
                <button className="button button-dark" onClick={() => { if (focusRunning) setFocusRunning(false); else { if (focusSeconds === 0) setFocusSeconds(focusMinutes * 60); setFocusRunning(true); } }}>{focusRunning ? "Pause" : focusSeconds === focusMinutes * 60 ? "Start" : "Resume"} <span className="button-arrow">↗</span></button>
              </div>
              <small>25 minutes is the default. Completed sessions add focus minutes and today&apos;s progress to the selected item.</small>
            </section>
            <section className="bezel week-heatmap">
              <span className="eyebrow">LAST SEVEN DAYS</span>
              <div className="heatmap-days">{Array.from({ length: 7 }, (_, index) => {
                const day = new Date();
                day.setDate(day.getDate() - 6 + index);
                const key = dateKey(day);
                const completions = activeItems.filter((item) => item.completion_dates.split(",").includes(key)).length;
                return <div key={key} className="heatmap-day"><small>{new Intl.DateTimeFormat("en", { weekday: "short" }).format(day)}</small><span className={completions ? "heatmap-cell active" : "heatmap-cell"}>{completions}</span></div>;
              })}</div>
            </section>
            <div className="focus-grid">
              <section className="focus-editor">
                <div className="focus-editor-art"><span>✳</span><span className="orbit orbit-one" /><span className="orbit orbit-two" /></div>
                <form className="stack-form" onSubmit={saveBrief}><span className="eyebrow">YOUR PERSONAL BRIEF</span><label>What are you making room for?<input value={briefTitle} onChange={(event) => setBriefTitle(event.target.value)} maxLength={120} required /></label><label>A gentle constraint<textarea value={briefConstraint} onChange={(event) => setBriefConstraint(event.target.value)} rows={3} maxLength={300} /></label><div className="brief-actions"><button className="button button-dark">Save your focus <span className="button-arrow">↗</span></button><button type="button" className="text-button" onClick={deleteBrief}>Clear brief</button></div></form>
              </section>
              <div className="insight-stack">
                <section className="insight-card"><span className="eyebrow">YOUR STEADY STEPS</span><strong>{activeItems.reduce((sum, item) => sum + item.streak, 0)}</strong><p>days of momentum across {activeItems.length} {activeItems.length === 1 ? "habit" : "habits"}</p><div className="insight-decoration">✳</div></section>
                <section className="bezel insight-spending"><span className="eyebrow">WHERE IT WENT</span><h3>Your spending by category</h3>
                  {Object.entries(categoryTotals).length ? Object.entries(categoryTotals).sort((a, b) => b[1] - a[1]).map(([category, amount]) => <div className="category-bar" key={category}><div><span>{category}</span><strong>{money(amount)}</strong></div><div className="budget-track"><span style={{ width: `${Math.max(4, amount / maxCategory * 100)}%` }} /></div></div>) : <p className="subtle-copy">Your category patterns will appear here.</p>}
                </section>
              </div>
            </div>
            <div className="insight-foot"><span>✦</span><p>Patterns are just information, not a grade. You get to decide what they mean.</p></div>
          </section>}

          {tab === "Settings" && <section className="section-page">
            <div className="page-heading"><div><span className="eyebrow"><span className="eyebrow-dot" /> Make it yours</span><h1>Your <em>space.</em></h1><p>Adjust your deck and keep a copy of what matters.</p></div></div>
            <div className="settings-layout">
              <section className="bezel settings-card"><span className="eyebrow">LOOK & FEEL</span><h2>A tone that feels like you</h2><p>Choose the palette you’d like to come home to.</p><div className="theme-options"><button className={theme === "system" ? "theme-option chosen" : "theme-option"} onClick={() => setTheme("system")}><span className="theme-swatch system-swatch" />System <small>Follow your device</small></button><button className={theme === "light" ? "theme-option chosen" : "theme-option"} onClick={() => setTheme("light")}><span className="theme-swatch light-swatch" />Morning light <small>Warm cream & sage</small></button><button className={theme === "dark" ? "theme-option chosen" : "theme-option"} onClick={() => setTheme("dark")}><span className="theme-swatch dark-swatch" />Evening calm <small>Deep forest & linen</small></button></div></section>
              <section className="bezel settings-card"><span className="eyebrow">MONTHLY BOUNDARIES</span><h2>Category budgets</h2><p>Set gentle limits. They live locally on this device.</p><div className="budget-settings">{["Food", "Transport", "Fitness", "Tech", "Other"].map((category) => <label key={category}>{category}<div className="budget-input"><span>₹</span><input aria-label={`${category} monthly budget`} type="number" min="0" step="1" value={budgets[category] ?? 0} onChange={(event) => updateBudget(category, event.target.value)} /></div></label>)}</div></section>
              <section className="bezel settings-card account-settings"><span className="eyebrow">YOUR ACCOUNT</span><h2>{session ? "Your deck is in sync." : "This is your local deck."}</h2><p>{session ? `Signed in as ${session.user.email}. Changes sync across your signed-in devices.` : "You can use everything here without an account. Sign in when you're ready to sync your deck."}</p><button className="button button-outline" onClick={() => setAuthOpen(true)}>{session ? "Manage account" : "Sign in or create account"} <span className="button-arrow">↗</span></button></section>
              <section className="bezel settings-card export-settings"><span className="eyebrow">YOUR DATA, YOURS</span><h2>Keep a copy</h2><p>Download your current items, expenses, and focus brief whenever you like.</p><div className="export-actions"><button className="button button-outline" onClick={() => exportData("json")}>Download JSON <span className="button-arrow">↓</span></button><button className="button button-outline" onClick={() => exportData("csv")}>Spending CSV <span className="button-arrow">↓</span></button></div><small>Includes {items.length} habits · {expenses.length} expenses · your focus brief</small></section>
            </div>
          </section>}
          <footer className="app-footer"><span>ResoDeck</span><span>Progress, at your own pace.</span><button onClick={() => setAuthOpen(true)}>{session ? "Account settings" : "Local-first · Learn about sync"}</button></footer>
        </div>
      </section>

      <nav className="mobile-tabbar" aria-label="Main navigation">
        {tabs.map((name, index) => <button key={name} onClick={() => setTab(name)} className={tab === name ? "active" : ""} aria-current={tab === name ? "page" : undefined}><span>{["◷", "◌", "✳", "⚙"][index]}</span><small>{name === "Focus & Insights" ? "Focus" : name}</small></button>)}
      </nav>

      {modal && <div className="dialog-scrim" role="presentation" onMouseDown={(event) => { if (event.target === event.currentTarget) { setModal(null); setEditingItem(null); setEditingExpense(null); } }}><section className="form-dialog" role="dialog" aria-modal="true" aria-labelledby="entry-title"><button className="dialog-close" onClick={() => { setModal(null); setEditingItem(null); setEditingExpense(null); }} aria-label="Close">×</button><span className="eyebrow"><span className="eyebrow-dot" /> A little at a time</span><h2 id="entry-title">{modal === "item" ? editingItem ? "Edit your intention." : "Add an intention." : editingExpense ? "Edit this expense." : "Note an expense."}</h2>
        {modal === "item" ? <form className="stack-form" onSubmit={createItem}><label>What would you like to do?<input value={itemName} onChange={(event) => setItemName(event.target.value)} required maxLength={100} placeholder="Take a short walk" /></label><label>Category<select value={itemCategory} onChange={(event) => setItemCategory(event.target.value)}>{CATEGORIES.map((category) => <option key={category} value={category}>{category[0].toUpperCase() + category.slice(1)}</option>)}</select></label><label>Repeats<select value={itemRecurrence} onChange={(event) => setItemRecurrence(event.target.value)}><option value="daily">Daily</option><option value="weekdays">Weekdays</option>{[1, 2, 3, 4, 5, 6, 7].map((day) => <option key={day} value={`weekly:${day}`}>Weekly · {["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][day - 1]}</option>)}</select></label><label>A note to yourself <span className="optional">(optional)</span><input value={itemNote} onChange={(event) => setItemNote(event.target.value)} maxLength={140} placeholder="Make it easy to begin" /></label><button className="button button-dark form-submit">{editingItem ? "Save changes" : "Add to today"} <span className="button-arrow">↗</span></button></form>
        : <form className="stack-form" onSubmit={createExpense}><label>Where did it go?<input value={expenseName} onChange={(event) => setExpenseName(event.target.value)} required maxLength={100} placeholder="The corner shop" /></label><div className="form-split"><label>Amount<input type="number" min="0.01" step="0.01" value={expenseAmount} onChange={(event) => setExpenseAmount(event.target.value)} required placeholder="0.00" /></label><label>Category<select value={expenseCategory} onChange={(event) => setExpenseCategory(event.target.value)}>{["Food", "Transport", "Fitness", "Tech", "Other"].map((category) => <option key={category}>{category}</option>)}</select></label></div><button className="button button-dark form-submit">{editingExpense ? "Save changes" : "Save expense"} <span className="button-arrow">↗</span></button></form>}
      </section></div>}
      {authOpen && <AuthDialog onClose={() => setAuthOpen(false)} session={session} onSession={setSession} />}
      {toast && <div role="status" className="toast-message">{toast}</div>}
    </main>
  );
}
