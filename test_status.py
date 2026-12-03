"""Selbsttest der Statuslogik: python3 test_status.py"""
from status import lage

def a(content, stop="end_turn"): return {"type": "assistant", "message": {"content": content, "stop_reason": stop}}
def u(content): return {"type": "user", "message": {"content": content}}
frage = a([{"type": "tool_use", "id": "1", "name": "AskUserQuestion", "input": {"questions": [{"question": "Welche Farbe?"}]}}], "tool_use")
assert lage([u("los"), frage], 30) == ("wartet", "Welche Farbe?")
wrap = a([{"type": "tool_use", "id": "2", "name": "mcp__ccd_turn__wrap_up", "input": {"recap": "x", "ask": "Einspielen?"}}], "tool_use")
fertig = [u([{"type": "tool_result", "tool_use_id": "2"}]), a([{"type": "text", "text": "Erledigt."}])]
assert lage([u("los"), wrap] + fertig, 5)[0] == "wartet"
assert lage([u("los"), wrap] + fertig + [u("Ja, einspielen"), a([{"type": "text", "text": "Ist live."}])], 5)[0] == "fertig"
laeuft = [u("los"), a([{"type": "tool_use", "id": "3", "name": "Bash", "input": {}}], "tool_use")]
assert lage(laeuft, 1)[0] == "arbeitet" and lage(laeuft, 30)[0] == "still"
assert lage([u("los"), a([{"type": "text", "text": "Soll ich weitermachen?"}])], 5)[0] == "wartet"
print("ok")
