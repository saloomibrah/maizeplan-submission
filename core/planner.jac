import from datetime { date }
import from uuid { uuid4 }

# Persistent graph nodes stay on the server. Clients receive plain view objects.
obj TaskView {
    has id: str, title: str, course: str, due: str, minutes: int,
        priority: int, done: bool;
}

obj Snapshot {
    has tasks: list[TaskView], focus: list[TaskView], today: str,
        total: int, completed: int, overdue: int, remaining_minutes: int,
        focus_minutes: int, budget: int;
}

node Task {
    has id: str, title: str, course: str, due: str, minutes: int,
        priority: int, done: bool = False;

    def view() -> TaskView {
        return TaskView(id=self.id, title=self.title, course=self.course,
                        due=self.due, minutes=self.minutes,
                        priority=self.priority, done=self.done);
    }
}

def validate(title: str, course: str, due: str, minutes: int, priority: int) -> None {
    if not title.strip() or len(title.strip()) > 120 {
        raise ValueError("Enter a task title of 1–120 characters.");
    }
    if not course.strip() or len(course.strip()) > 40 {
        raise ValueError("Enter a course or category of 1–40 characters.");
    }
    if len(due) != 10 or date.fromisoformat(due).isoformat() != due {
        raise ValueError("Enter a date in YYYY-MM-DD format.");
    }
    if minutes < 5 or minutes > 720 {
        raise ValueError("Estimated effort must be between 5 and 720 minutes.");
    }
    if priority < 1 or priority > 3 {
        raise ValueError("Priority must be 1, 2, or 3.");
    }
}

# Task ordering is deterministic: nearest deadlines, higher priority, then ID.
def ranked(tasks: list[TaskView]) -> list[TaskView] {
    return sorted(tasks, key=lambda (t: TaskView) -> tuple[str, int, str] {
        return (t.due, -t.priority, t.id);
    });
}

def summarize(tasks: list[TaskView], today: str, budget: int) -> Snapshot {
    if budget < 15 or budget > 720 {
        raise ValueError("Study budget must be 15–720 minutes.");
    }
    ordered = ranked(tasks);
    pending = [t for t in ordered if not t.done];
    chosen: list[TaskView] = [];
    used = 0;
    for t in pending {
        if used + t.minutes <= budget {
            chosen.append(t);
            used += t.minutes;
        }
    }
    return Snapshot(tasks=ordered, focus=chosen, today=today, total=len(tasks),
        completed=len(tasks)-len(pending),
        overdue=len([t for t in pending if t.due < today]),
        remaining_minutes=sum([t.minutes for t in pending]),
        focus_minutes=used, budget=budget);
}

def:pub get_plan(budget: int = 120) -> Snapshot {
    return summarize([t.view() for t in [root -->][?:Task]],
                     date.today().isoformat(), budget);
}

def:pub add_task(title: str, course: str, due: str, minutes: int = 30, priority: int = 2) -> TaskView {
    validate(title, course, due, minutes, priority);
    task = Task(id=str(uuid4()), title=title.strip(), course=course.strip(),
                due=due, minutes=minutes, priority=priority);
    root ++> task;
    return task.view();
}

# Set instead of toggle so a retried request is idempotent.
def:pub set_done(id: str, done: bool) -> bool {
    for t in [root -->][?:Task] {
        if t.id == id {
            t.done = done;
            return True;
        }
    }
    return False;
}

def:pub edit_task(id: str, title: str, course: str, due: str, minutes: int, priority: int) -> bool {
    validate(title, course, due, minutes, priority);
    for t in [root -->][?:Task] {
        if t.id == id {
            t.title = title.strip();
            t.course = course.strip();
            t.due = due;
            t.minutes = minutes;
            t.priority = priority;
            return True;
        }
    }
    return False;
}
