import from "@jac/mobui" { View, Text, Pressable, TextInput, ScrollView, StyleSheet }
import from core.planner { TaskView, Snapshot, get_plan, add_task, set_done }

glob styles = StyleSheet.create({
    "screen": {"flex":1, "backgroundColor":"#f5f6f8"},
    "body": {"padding":20, "paddingTop":50, "gap":16},
    "brand": {"fontSize":14, "color":"#ffce42", "fontWeight":"bold"},
    "hero": {"backgroundColor":"#10263f", "borderRadius":16, "padding":20, "gap":8},
    "heroTitle": {"fontSize":27, "fontWeight":"bold", "color":"#fff"},
    "heroText": {"fontSize":14, "color":"#cbd7e5"},
    "panel": {"padding":16, "borderRadius":14, "backgroundColor":"#fff", "gap":10, "borderWidth":1, "borderColor":"#e0e4eb"},
    "heading": {"fontSize":19, "fontWeight":"bold", "color":"#142238"},
    "muted": {"color":"#65758a", "fontSize":13},
    "input": {"borderWidth":1, "borderColor":"#ccd4df", "padding":12, "borderRadius":8, "color":"#142238", "backgroundColor":"#fafbfc"},
    "button": {"backgroundColor":"#ffcb43", "padding":13, "borderRadius":9, "alignItems":"center"},
    "label": {"fontWeight":"bold", "color":"#142238"},
    "secondary": {"backgroundColor":"#e8edf3", "padding":10, "borderRadius":8, "alignItems":"center"},
    "row": {"flexDirection":"row", "alignItems":"center", "gap":10, "borderTopWidth":1, "borderColor":"#e8edf3", "paddingTop":12},
    "content": {"flex":1, "gap":4},
    "check": {"padding":10, "backgroundColor":"#e8edf3", "borderRadius":8},
    "error": {"color":"#a3392d", "fontSize":14}
});

def:pub app -> JsxElement {
    has plan: Snapshot | None = None, title: str = "", course: str = "",
        due: str = "", busy: bool = False, error: str = "", server: str = "";
    async def refresh {
        try {
            fresh = await get_plan(120);
            plan = fresh;
            if not due { due = fresh.today; }
            error = "";
        } except Exception { error = "Could not load your tasks. Check the connection and refresh."; }
    }
    async can with entry { await refresh(); }

    async def connect {
        address = server.strip().rstrip("/");
        if not address.startswith("http://") and not address.startswith("https://") {
            error = "Enter the web server address, including http:// or https://.";
            return;
        }
        globalThis.__JAC_API_BASE_URL__ = address;
        await refresh();
    }

    async def save {
        if busy { return; }
        busy = True;
        try {
            _ = await add_task(title, course, due, 30, 2);
            title = "";
            course = "";
            await refresh();
        } except Exception { error = "Unable to add task. Check title, course, and date (YYYY-MM-DD)."; }
        busy = False;
    }

    async def complete(t: TaskView) {
        if busy { return; }
        busy = True;
        try {
            ok = await set_done(t.id, not t.done);
            if ok { await refresh(); }
            else { error = "Task not found."; }
        } except Exception { error = "Unable to update. Retry."; }
        busy = False;
    }

    <ScrollView style={styles.screen} contentContainerStyle={styles.body}>
      <View style={styles.hero}>
        <Text style={styles.brand}>MAIZEPLAN</Text>
        <Text style={styles.heroTitle}>Your day, in focus.</Text>
        <Text style={styles.heroText}>{plan.today if plan is not None else "Loading…"}</Text>
        <Text style={styles.heroText}>{str(plan.total-plan.completed) if plan is not None else "0"} open tasks · {str(plan.overdue) if plan is not None else "0"} overdue</Text>
      </View>
      {<Text style={styles.error}>{error}</Text> if error else <View/>}
      <Pressable style={styles.secondary} onPress={refresh}><Text style={styles.label}>↻ Refresh shared plan</Text></Pressable>
      <View style={styles.panel}>
        <Text style={styles.heading}>Connect to web planner</Text>
        <Text style={styles.muted}>Optional: use the same server address as your desktop, without /api/planner.</Text>
        <TextInput style={styles.input} placeholder="http://192.168.1.10:8000" value={server} onChangeText={lambda(t: str) { server=t; }} autoCapitalize="none"/>
        <Pressable style={styles.secondary} onPress={connect}><Text style={styles.label}>Connect</Text></Pressable>
      </View>
      <View style={styles.panel}>
        <Text style={styles.heading}>Quick add</Text>
        <TextInput style={styles.input} placeholder="Task name" value={title} onChangeText={lambda(t: str) { title=t; }}/>
        <TextInput style={styles.input} placeholder="Course or category" value={course} onChangeText={lambda(t: str) { course=t; }}/>
        <TextInput style={styles.input} placeholder="YYYY-MM-DD" value={due} onChangeText={lambda(t: str) { due=t; }}/>
        <Text style={styles.muted}>30 minute estimate · normal priority. Edit on the web.</Text>
        <Pressable style={styles.button} disabled={busy or not title.strip() or not course.strip() or not due} onPress={save}><Text style={styles.label}>Add task</Text></Pressable>
      </View>
      <View style={styles.panel}>
        <Text style={styles.heading}>Your deadlines</Text>
        {<Text style={styles.muted}>No tasks yet.</Text> if plan is not None and len(plan.tasks)==0 else <View/>}
        {<View>{[<View style={styles.row} key={t.id}><Pressable style={styles.check} disabled={busy} onPress={lambda { complete(t); }}><Text style={styles.label}>{"✓" if t.done else "○"}</Text></Pressable><View style={styles.content}><Text style={styles.label}>{t.title}</Text><Text style={styles.muted}>{t.course} · {t.due} · {str(t.minutes)}m</Text><Text style={styles.muted}>{"Completed" if t.done else "Open"}</Text></View></View> for t in plan.tasks]}</View> if plan is not None else <View/>}
      </View>
    </ScrollView>
}
