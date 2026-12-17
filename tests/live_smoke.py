"""Check live Jac endpoints on a running instance. Uses one synthetic task.
The fixture is left complete (not deleted); use a disposable fresh checkout.
"""
from datetime import date
from uuid import uuid4
from urllib.request import Request, urlopen
import json
import os

base = os.getenv("MAIZEPLAN_URL", "http://127.0.0.1:8000/api/planner").rstrip("/")

def rpc(name, **kwargs):
    req = Request(base+"/function/"+name, data=json.dumps(kwargs).encode(),
                  headers={"Content-Type":"application/json"}, method="POST")
    with urlopen(req, timeout=20) as response:
        data = json.load(response)
    assert data["ok"], data
    return data["data"]["result"]

title = "SMOKE-" + uuid4().hex[:8]
task = rpc("add_task", title=title, course="TEST", due=date.today().isoformat(),
           minutes=30,priority=3)
tid = task["id"]
try:
    p = rpc("get_plan",budget=120)
    assert any(t["id"] == tid and t["title"] == title for t in p["tasks"])
    assert rpc("edit_task",id=tid,title=title+" edited",course="TEST",
               due=date.today().isoformat(),minutes=45,priority=2)
    assert rpc("set_done",id=tid,done=True)
    assert rpc("set_done",id=tid,done=True)
    p = rpc("get_plan",budget=120)
    t = next(t for t in p["tasks"] if t["id"]==tid)
    assert t["done"] and t["minutes"]==45 and t["title"]==title+" edited"
    assert rpc("set_done",id=tid,done=False)
    assert not next(t for t in rpc("get_plan",budget=120)["tasks"] if t["id"]==tid)["done"]
finally:
    rpc("set_done",id=tid,done=True)
print("PASS: actual server add/list/edit/complete/retry/reopen.")
print("Completed fixture:",tid)
