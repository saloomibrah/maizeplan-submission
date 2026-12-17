"""UI smoke against a deliberately mocked API, NOT evidence of persistence.
Run after the two browser builds: python tests/ui_mock.py
Requires Python Playwright and Chromium installed.
"""
import os
from datetime import date
from pathlib import Path
from urllib.parse import urlsplit
from playwright.sync_api import sync_playwright, expect

ROOT = Path(__file__).resolve().parents[1]
TODAY = date.today().isoformat()
tasks = []
errors = []

def rpc(name, data):
    if name == "add_task":
        item = {**data, "id": str(len(tasks)+1), "done": False}
        tasks.append(item)
        return item
    if name == "set_done":
        target = next(t for t in tasks if t["id"] == data["id"])
        target["done"] = data["done"]
        return True
    if name == "edit_task":
        target = next(t for t in tasks if t["id"] == data["id"])
        target.update(data)
        return True
    if name == "get_plan":
        budget = data.get("budget",120)
        ordered = sorted(tasks,key=lambda t:(t["due"],-t["priority"],t["id"]))
        open_tasks = [t for t in ordered if not t["done"]]
        used, focus = 0, []
        for t in open_tasks:
            if used+t["minutes"]<=budget:
                focus.append(t)
                used+=t["minutes"]
        return {"tasks":ordered, "focus":focus, "today":TODAY, "total":len(tasks),
                "completed":len(tasks)-len(open_tasks), "overdue":sum(t["due"]<TODAY for t in open_tasks),
                "remaining_minutes":sum(t["minutes"] for t in open_tasks),
                "focus_minutes":used,"budget":budget}
    raise ValueError(name)

def handle(route, app):
    url = urlsplit(route.request.url)
    path = url.path
    if "/function/" in path:
        name = path.split("/function/")[-1]
        result = rpc(name, route.request.post_data_json)
        route.fulfill(json={"ok":True,"type":"response","data":{"result":result,"reports":[]},"error":None,"meta":{"extra":{"http_status":200}}})
        return
    filename = ROOT/".jac"/"client"/app/"dist"/(path.lstrip("/") or "index.html")
    if filename.is_file():
        route.fulfill(path=str(filename))
    else:
        route.fulfill(status=404,body="Not found")

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=os.environ.get("CHROMIUM_EXECUTABLE"))
    web = browser.new_page(viewport={"width":1280,"height":900})
    web.on("pageerror",lambda e: errors.append(str(e)))
    web.route("http://planner.test/**",lambda r:handle(r,"web"))
    web.goto("http://planner.test/")
    expect(web.get_by_role("heading",name="Make time for what matters.")).to_be_visible()
    web.get_by_placeholder("e.g. Finish EECS project").fill("Finish report")
    web.get_by_placeholder("EECS 449").fill("EECS 449")
    expect(web.locator('input[type="date"]')).to_have_value(TODAY)
    web.get_by_role("button",name="Add to planner").click()
    expect(web.get_by_role("button",name="Complete Finish report")).to_be_visible()
    web.get_by_role("button",name="Edit",exact=True).click()
    web.get_by_placeholder("e.g. Finish EECS project").fill("Finish revised report")
    web.get_by_role("button",name="Save changes").click()
    expect(web.get_by_role("button",name="Complete Finish revised report")).to_be_visible()
    web.get_by_role("button",name="Complete Finish revised report").click()
    expect(web.get_by_role("button",name="Reopen Finish revised report")).to_be_visible()
    web.get_by_role("button",name="Reopen Finish revised report").click()
    expect(web.get_by_role("button",name="Complete Finish revised report")).to_be_visible()
    web.get_by_role("button",name="60 min").click()
    expect(web.get_by_text("30 of 60 minutes planned")).to_be_visible()
    mobile = browser.new_page(viewport={"width":390,"height":844})
    mobile.on("pageerror",lambda e:errors.append(str(e)))
    mobile.route("http://mobile.test/**",lambda r:handle(r,"mobile"))
    mobile.goto("http://mobile.test/")
    expect(mobile.get_by_text("Finish revised report")).to_be_visible()
    mobile.get_by_placeholder("Task name").fill("Practice algorithms")
    mobile.get_by_placeholder("Course or category").fill("EECS 281")
    mobile.get_by_text("Add task",exact=True).click()
    expect(mobile.get_by_text("Practice algorithms")).to_be_visible()
    web.get_by_role("button",name="Refresh").click()
    expect(web.get_by_role("button",name="Complete Practice algorithms")).to_be_visible()
    assert not errors, errors
    print("PASS: web add/edit/complete/reopen/budget; mobile list/add; shared mocked API refresh; no page errors.")
    browser.close()
