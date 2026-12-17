"""Fake GitHub API for the bootstrap tests: python3 fakegh.py <port> <dir>. <dir>/state.json drives the answers."""
import http.server, json, os, sys

PORT, DIR = int(sys.argv[1]), sys.argv[2]
GOOD = "Bearer test-token-ok"


class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send(self, code, body=b"", ctype="application/json"):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        st = json.load(open(os.path.join(DIR, "state.json")))
        if self.headers.get("Authorization") != GOOD:
            return self.send(401, b'{"message":"Bad credentials"}')
        p = self.path
        if p == "/repos/" + st["repo"]:
            return self.send(200, b"{}")
        if p.startswith("/assets/"):
            f = os.path.join(DIR, "assets", p[len("/assets/"):])
            return self.send(200, open(f, "rb").read(), "application/octet-stream") if os.path.isfile(f) else self.send(404)
        rel = st.get("release")
        if rel and (p == "/repos/%s/releases/latest" % st["repo"] or p == "/repos/%s/releases/tags/%s" % (st["repo"], rel["tag_name"])):
            base = "http://127.0.0.1:%d/assets/" % PORT
            d = dict(rel, assets=[{"name": n, "url": base + n} for n in sorted(os.listdir(os.path.join(DIR, "assets")))])
            return self.send(200, json.dumps(d).encode())
        self.send(404, b'{"message":"Not Found"}')


http.server.HTTPServer(("127.0.0.1", PORT), H).serve_forever()
