test "deadline order and priority break ties" {
    a = TaskView(id="a", title="A", course="EECS", due="2026-12-20", minutes=25, priority=1, done=False);
    b = TaskView(id="b", title="B", course="EECS", due="2026-12-20", minutes=40, priority=3, done=False);
    c = TaskView(id="c", title="C", course="EECS", due="2026-12-19", minutes=20, priority=1, done=False);
    p = summarize([a,b,c],"2026-12-20",60);
    assert [t.id for t in p.tasks] == ["c","b","a"];
    assert [t.id for t in p.focus] == ["c","b"];
    assert p.focus_minutes == 60;
    assert p.overdue == 1;
    assert p.remaining_minutes == 85;
}
test "skips completed and tasks that do not fit" {
    a = TaskView(id="a",title="Big",course="Math",due="2026-12-18",minutes=180,priority=3,done=False);
    b = TaskView(id="b",title="Small",course="Math",due="2026-12-19",minutes=30,priority=2,done=False);
    c = TaskView(id="c",title="Done",course="Math",due="2026-12-17",minutes=30,priority=2,done=True);
    p = summarize([a,b,c],"2026-12-20",60);
    assert [t.id for t in p.focus] == ["b"];
    assert p.completed == 1;
    assert p.overdue == 2;
    assert p.remaining_minutes == 210;
}
test "empty plan" {
    p = summarize([],"2026-12-20",60);
    assert p.total == 0;
    assert p.focus_minutes == 0;
    assert p.remaining_minutes == 0;
}
test "input validation" {
    validate("task","course","2026-12-20",30,2);
    invalid = False;
    try { validate(" ","course","2026-12-20",30,2); }
    except ValueError { invalid=True; }
    assert invalid;
    invalid = False;
    try { validate("Task","course","2026-02-30",30,2); }
    except ValueError { invalid=True; }
    assert invalid;
    invalid = False;
    try { validate("Task","course","2026-12-20",2,2); }
    except ValueError { invalid=True; }
    assert invalid;
}
test "create edit complete reopen and missing IDs" {
    t = add_task("Synthetic task","EECS","2026-12-20",30,2);
    try {
        p = get_plan(120);
        assert len([v for v in p.tasks if v.id == t.id]) == 1;
        assert edit_task(t.id,"Edited","EECS","2026-12-21",45,3);
        assert set_done(t.id,True);
        assert set_done(t.id,True);
        p = get_plan(120);
        found = [v for v in p.tasks if v.id == t.id][0];
        assert found.done;
        assert found.title == "Edited";
        assert found.minutes == 45;
        assert not set_done("not-a-real-id",True);
        assert set_done(t.id,False);
        p = get_plan(120);
        assert not [v for v in p.tasks if v.id == t.id][0].done;
    } finally {
        for record in [root -->][?:Task] {
            if record.id == t.id { del record; }
        }
    }
}
