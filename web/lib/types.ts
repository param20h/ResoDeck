export type TrackableItem = {
  id: string;
  user_id?: string;
  title: string;
  category: string;
  streak: number;
  recurrence_rule: string;
  is_done_today: boolean;
  focus_minutes_total: number;
  completion_dates: string;
  target_note: string;
  snoozed_until: string | null;
  reminder_at: string | null;
  updated_at: string;
  deleted_at: string | null;
};

export type Expense = {
  id: string;
  user_id?: string;
  amount: number;
  merchant: string;
  category: string;
  source: string;
  created_at: string;
  updated_at: string;
  deleted_at: string | null;
};

export type ChallengeBrief = {
  user_id?: string;
  title: string;
  constraint_note: string;
  updated_at: string;
  deleted_at: string | null;
};

export type AppTab = "Today" | "Spending" | "Focus & Insights" | "Settings";

export const CATEGORIES = ["habit", "goal", "item"];

export const starterItems: TrackableItem[] = [
  {
    id: "local-water",
    title: "Drink a glass of water",
    category: "habit",
    streak: 6,
    recurrence_rule: "daily",
    is_done_today: false,
    focus_minutes_total: 0,
    completion_dates: "",
    target_note: "A gentle start to the day",
    snoozed_until: null,
    reminder_at: null,
    updated_at: new Date().toISOString(),
    deleted_at: null,
  },
  {
    id: "local-read",
    title: "Read for 20 minutes",
    category: "habit",
    streak: 3,
    recurrence_rule: "daily",
    is_done_today: true,
    focus_minutes_total: 0,
    completion_dates: "",
    target_note: "Make room for a good idea",
    snoozed_until: null,
    reminder_at: null,
    updated_at: new Date().toISOString(),
    deleted_at: null,
  },
  {
    id: "local-walk",
    title: "Take an evening walk",
    category: "goal",
    streak: 2,
    recurrence_rule: "daily",
    is_done_today: false,
    focus_minutes_total: 0,
    completion_dates: "",
    target_note: "Outside, even for a little while",
    snoozed_until: null,
    reminder_at: null,
    updated_at: new Date().toISOString(),
    deleted_at: null,
  },
];

export const starterExpenses: Expense[] = [
  {
    id: "local-market",
    amount: 12.5,
    merchant: "Sunday market",
    category: "Food",
    source: "manual",
    created_at: new Date().toISOString(),
    updated_at: new Date().toISOString(),
    deleted_at: null,
  },
  {
    id: "local-coffee",
    amount: 5.75,
    merchant: "Slow mornings",
    category: "Food",
    source: "manual",
    created_at: new Date(Date.now() - 86400000).toISOString(),
    updated_at: new Date().toISOString(),
    deleted_at: null,
  },
];

export const starterBrief: ChallengeBrief = {
  title: "A little more present",
  constraint_note: "Small steps, every day.",
  updated_at: new Date().toISOString(),
  deleted_at: null,
};
