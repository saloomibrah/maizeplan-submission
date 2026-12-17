import "./main.css";
import from core.planner { TaskView, Snapshot, get_plan, add_task, set_done, edit_task }

def:pub app -> JsxElement {
    has plan: Snapshot | None = None, title: str = "", course: str = "",
        due: str = "", mins: str = "30", priority: str = "2",
        budget: int = 120, filter: str = "all", editing: str = "",
        busy: bool = False, error: str = "";

    async def refresh {
        try {
            fresh = await get_plan(budget);
            plan = fresh;
            if not due { due = fresh.today; }
            error = "";
        } except Exception { error = "Could not load your plan. Use Refresh to retry."; }
    }
    async can with entry { await refresh(); }

    def reset {
        editing = "";
        title = "";
        course = "";
        if plan is not None { due = plan.today; }
        mins = "30";
        priority = "2";
    }

    async def save {
        if busy { return; }
        busy = True;
        error = "";
        try {
            if editing {
                ok = await edit_task(editing, title, course, due, int(mins), int(priority));
                if not ok { error = "Task not found. Refresh and try again."; busy = False; return; }
            } else {
                _ = await add_task(title, course, due, int(mins), int(priority));
            }
            reset();
            await refresh();
        } except Exception { error = "Could not save. Check the title, category, date, and effort (5–720 min)."; }
        busy = False;
    }
    async def complete(t: TaskView) {
        if busy { return; }
        busy = True;
        try {
            ok = await set_done(t.id, not t.done);
            if ok { await refresh(); }
            else { error = "Task not found."; }
        } except Exception { error = "Could not update the task. Please retry."; }
        busy = False;
    }
    def begin_edit(t: TaskView) {
        editing = t.id;
        title = t.title;
        course = t.course;
        due = t.due;
        mins = str(t.minutes);
        priority = str(t.priority);
    }
    async def choose_budget(n: int) {
        budget = n;
        try { plan = await get_plan(n); error = ""; }
        except Exception { error = "Could not update study queue."; }
    }

    rows: list[TaskView] = [] if plan is None else [
        t for t in plan.tasks if filter == "all" or
        (filter == "open" and not t.done) or (filter == "done" and t.done)
    ];
    total = 0 if plan is None else plan.total;
    finished = 0 if plan is None else plan.completed;
    percent = int(100 * finished / total) if total > 0 else 0;

    <div className="shell">
      <aside className="sidebar">
        <div className="brand"><span className="brand-icon">M</span><span>MaizePlan</span></div>
        <div className="side-caption">WORKSPACE</div>
        <button className="nav-active" onClick={lambda { filter = "all"; }}>Overview</button>
        <button className="nav-button" onClick={lambda { filter = "open"; }}>Open tasks</button>
        <button className="nav-button" onClick={lambda { filter = "done"; }}>Completed</button>
        <div className="side-foot">Your coursework.<br/>One clear plan.</div>
      </aside>
      <main className="main">
        <div className="topbar"><span className="eyebrow">PERSONAL PLANNER</span><button className="quiet" onClick={refresh}>↻ Refresh</button></div>
        <h1>Make time for what matters.</h1>
        <p className="subtitle">{plan.today if plan is not None else "Loading your workspace…"} · Organize your deadlines and build a study plan.</p>
        {<div className="error" role="alert">{error}</div> if error else <div/>}
        <div className="metrics">
          <div className="metric"><span>Open tasks</span><strong>{total-finished}</strong></div>
          <div className="metric"><span>Overdue</span><strong className="danger">{plan.overdue if plan is not None else 0}</strong></div>
          <div className="metric"><span>Work remaining</span><strong>{plan.remaining_minutes if plan is not None else 0}<small> min</small></strong></div>
          <div className="metric"><span>Overall progress</span><strong>{percent}%</strong><progress value={finished} max={total if total > 0 else 1}/></div>
        </div>
        <div className="columns">
          <section className="card">
            <div className="card-header"><h2>Study queue</h2><span className="chip">By deadline</span></div>
            <p className="muted">How much time do you have? Fit the nearest deadlines into your session.</p>
            <div className="tabs">{[<button key={str(n)} className={"tab selected" if budget == n else "tab"} onClick={lambda { choose_budget(n); }}>{n} min</button> for n in [30,60,120,180]]}</div>
            {<p className="queue-summary">{plan.focus_minutes} of {plan.budget} minutes planned</p> if plan is not None else <p>Loading…</p>}
            {<div className="empty">No whole tasks fit. Try a longer session, or break a large task into smaller pieces.</div> if plan is not None and len(plan.focus) == 0 else <div/>}
            {<div>{[<div className="queue-row" key={t.id}><div><strong>{t.title}</strong><p>{t.course} · {t.due}</p></div><span>{t.minutes}m</span></div> for t in plan.focus]}</div> if plan is not None else <div/>}
          </section>
          <section className="card form-card">
            <h2>{ "Edit task" if editing else "Add a task" }</h2>
            <label>Task<input value={title} placeholder="e.g. Finish EECS project" maxLength={120} onChange={lambda (e: ChangeEvent) { title = e.target.value; }}/></label>
            <label>Course or category<input value={course} placeholder="EECS 449" maxLength={40} onChange={lambda (e: ChangeEvent) { course = e.target.value; }}/></label>
            <div className="form-grid"><label>Due date<input type="date" value={due} onChange={lambda (e: ChangeEvent) { due = e.target.value; }}/></label>
            <label>Effort (min)<input type="number" min="5" max="720" value={mins} onChange={lambda (e: ChangeEvent) { mins = e.target.value; }}/></label></div>
            <label>Priority<select value={priority} onChange={lambda (e: ChangeEvent) { priority = e.target.value; }}><option value="1">Low</option><option value="2">Normal</option><option value="3">High</option></select></label>
            <button className="primary" disabled={busy or not title.strip() or not course.strip() or not due} onClick={save}>{"Save changes" if editing else "Add to planner"}</button>
            {<button className="quiet" onClick={reset}>Cancel editing</button> if editing else <div/>}
          </section>
        </div>
        <section className="card tasks">
          <div className="card-header"><h2>All deadlines</h2><div className="tabs">{[<button className={"tab selected" if filter == f else "tab"} key={f} onClick={lambda { filter = f; }}>{f}</button> for f in ["all","open","done"]]}</div></div>
          {<p className="empty">No tasks here yet. Add a deadline to get started.</p> if len(rows) == 0 else <div/>}
          {[<div className="task-row" key={t.id}>
             <button className={"check checked" if t.done else "check"} aria-label={"Reopen "+t.title if t.done else "Complete "+t.title} disabled={busy} onClick={lambda { complete(t); }}>{ "✓" if t.done else "○" }</button>
             <div className="task-info"><strong className={"completed" if t.done else ""}>{t.title}</strong><p>{t.course} · {t.due}</p></div>
             <span className={"priority high" if t.priority == 3 else "priority"}>{["Low","Normal","High"][t.priority-1]}</span>
             <span className="effort">{t.minutes}m</span><button className="quiet" onClick={lambda { begin_edit(t); }}>Edit</button>
           </div> for t in rows]}
        </section>
      </main>
    </div>
}
