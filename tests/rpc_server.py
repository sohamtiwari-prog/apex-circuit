#!/usr/bin/env python3
"""A stand-in for Supabase's REST API, for tests: POST /rest/v1/rpc/<fn>
with JSON arguments calls that database function (as the anon role, like the
game's publishable key does) and answers the way PostgREST does: rows as a
JSON array, a single value bare. Needs a Postgres with server/*.sql loaded.

    python3 tests/rpc_server.py <port> "<libpq dsn>"
"""
import json
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import psycopg2
import psycopg2.extras

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 3100
DSN = sys.argv[2] if len(sys.argv) > 2 else "dbname=postgres"


def call(fn, args):
    conn = psycopg2.connect(DSN)
    conn.autocommit = True
    try:
        cur = conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor)
        cur.execute("set role anon")
        cur.execute("select proretset, prorettype::regtype::text as t from pg_proc where proname = %s", (fn,))
        info = cur.fetchone()
        if info is None:
            return 404, {"message": "no function " + fn}
        named = ", ".join("%s => %%(%s)s" % (k, k) for k in args)
        vals = {k: (json.dumps(v) if isinstance(v, (dict, list)) else v) for k, v in args.items()}
        if info["proretset"] or info["t"] == "record":
            cur.execute("select * from public.%s(%s)" % (fn, named), vals)
            rows = cur.fetchall()
            return 200, [{k: (v.isoformat() if hasattr(v, "isoformat") else v) for k, v in r.items()} for r in rows]
        cur.execute("select public.%s(%s) as v" % (fn, named), vals)
        return 200, cur.fetchone()["v"]
    except psycopg2.Error as e:
        return 400, {"message": str(e)}
    finally:
        conn.close()


class H(BaseHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        args = json.loads(self.rfile.read(n) or b"{}")
        fn = self.path.rsplit("/", 1)[-1]
        code, out = call(fn, args)
        body = json.dumps(out).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *a):
        pass


ThreadingHTTPServer(("127.0.0.1", PORT), H).serve_forever()
