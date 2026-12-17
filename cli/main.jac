import argparse;
import os;
import json;
import from urllib.request { Request, urlopen }

# CLI invokes the same HTTP service as the web or phone. No separate local DB.
def rpc(name: str, body: dict[str, any]) -> any {
    base = os.environ.get("MAIZEPLAN_URL", "http://127.0.0.1:8000/api/planner").rstrip("/");
    req = Request(base+"/function/"+name, data=json.dumps(body).encode(),
                  headers={"Content-Type":"application/json"}, method="POST");
    with urlopen(req, timeout=15) as response {
        data = json.loads(response.read().decode());
        if not data["ok"] { raise ValueError(str(data["error"])); }
        return data["data"]["result"];
    }
}

def main() -> None {
    parser = argparse.ArgumentParser(prog="maizeplan", description="Personal assignment planner");
    subs = parser.add_subparsers(dest="command", required=True);
    add = subs.add_parser("add", help="Create a task");
    add.add_argument("title");
    add.add_argument("--course", required=True);
    add.add_argument("--due", required=True);
    add.add_argument("--minutes", type=int, `default=30);
    add.add_argument("--priority", type=int, choices=[1,2,3], `default=2);
    list_cmd = subs.add_parser("list", help="List tasks");
    list_cmd.add_argument("--all", action="store_true");
    focus = subs.add_parser("focus", help="Build a deadline-first study queue");
    focus.add_argument("--minutes", type=int, `default=120);
    done = subs.add_parser("done", help="Mark task complete");
    done.add_argument("id");
    reopen = subs.add_parser("reopen", help="Reopen a completed task");
    reopen.add_argument("id");
    args = parser.parse_args();
    try {
        if args.command == "add" {
            task = rpc("add_task", {"title":args.title, "course":args.course, "due":args.due, "minutes":args.minutes, "priority":args.priority});
            print("Added: " + task["title"] + " (" + task["id"] + ")");
        } elif args.command == "done" or args.command == "reopen" {
            if not rpc("set_done", {"id":args.id, "done":args.command=="done"}) {
                parser.error("Task ID not found; run list --all.");
            }
            print("Updated.");
        } else {
            budget = args.minutes if args.command == "focus" else 120;
            p = rpc("get_plan", {"budget":budget});
            print("MaizePlan | " + p["today"]);
            print(str(p["completed"]) + "/" + str(p["total"]) + " complete; " + str(p["overdue"]) + " overdue");
            rows = p["focus"] if args.command == "focus" else p["tasks"];
            if args.command == "focus" {
                print("Study queue: " + str(p["focus_minutes"]) + "/" + str(budget) + " minutes");
            }
            for t in rows {
                if args.command == "list" and t["done"] and not args.all { continue; }
                marker = "✓" if t["done"] else "○";
                print(marker + " " + t["title"] + " | " + t["course"] + " | due " + t["due"] + " | " + str(t["minutes"]) + " min | " + t["id"]);
            }
        }
    } except Exception as e {
        parser.error("Request failed: " + str(e) + ". Is the MaizePlan server running?");
    }
}

with entry { main(); }
