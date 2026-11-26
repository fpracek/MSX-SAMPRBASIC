// VDP and memory views of the debugger: drives the Debug Adapter (src/debug.ts) over DAP against a small cartridge that sets up SCREEN 2 and writes the VRAM.
const cp = require("child_process"), fs = require("fs"), os = require("os"), path = require("path"), { PassThrough } = require("stream");
const root = path.resolve(__dirname, "..");
const out = path.join(os.tmpdir(), "spb-dap-vram-test.cjs");
cp.execSync(`node "${path.join(root, "node_modules", "esbuild", "bin", "esbuild")}" src/debug.ts --bundle --platform=node --format=cjs --outfile="${out}" --log-level=error`, { cwd: root });
const { SamprDebugSession } = require(out);

const OPENMSX = process.env.OPENMSX || "E:/Dropbox/FAUSTO/SVILUPPI/MSX/EMULATORI/openMSX/openmsx.exe";
const proj = fs.mkdtempSync(path.join(os.tmpdir(), "vram-dap-"));
const prog = path.join(proj, "VRAMT000.SPB");
fs.writeFileSync(prog, ["OPTION TARGET ROM32", "SCREEN 2", "DIM bb(3) AS BYTE", "bb(2) = 200", "VPOKE 8192, 170", "VPOKE 8193, 85", "VPOKE 8194, 66", "a = 1", "b = 2", "END", ""].join("\r\n"), "latin1");

const session = new SamprDebugSession({ toolsDir: path.join(root, "tools"), extensionPath: root, cfg: () => ({ openmsx: OPENMSX, machine: "Philips_NMS_8250", extension: "", fullSpeed: true, dosFiles: "", askDate: false }) });
const input = new PassThrough(), output = new PassThrough();
session.start(input, output);
let seq = 1, buf = "";
const waiters = [], events = [], responses = new Map();
output.on("data", (d) => {
  buf += d.toString("latin1");
  for (;;) {
    const m = /^Content-Length: (\d+)\r\n\r\n/.exec(buf);
    if (!m) return;
    const n = parseInt(m[1], 10), start = m[0].length;
    if (buf.length < start + n) return;
    const msg = JSON.parse(Buffer.from(buf.slice(start, start + n), "latin1").toString("utf8"));
    buf = buf.slice(start + n);
    if (msg.type === "response") responses.get(msg.request_seq)?.(msg);
    else if (msg.type === "event") { events.push(msg); for (const w of waiters.slice()) w(msg); }
  }
});
const req = (command, args) => new Promise((res) => {
  const s = seq++;
  responses.set(s, res);
  const body = JSON.stringify({ seq: s, type: "request", command, arguments: args });
  input.write(`Content-Length: ${Buffer.byteLength(body)}\r\n\r\n${body}`);
});
const waitEvent = (name, ms = 60000) => new Promise((res, rej) => {
  const old = events.findIndex((e) => e.event === name);
  if (old >= 0) { res(events.splice(old, 1)[0]); return; }
  const t = setTimeout(() => rej(new Error("timeout waiting for " + name + " (events: " + events.map((e) => e.event) + ")")), ms);
  const w = (e) => { if (e.event === name) { clearTimeout(t); waiters.splice(waiters.indexOf(w), 1); events.splice(events.indexOf(e), 1); res(e); } };
  waiters.push(w);
});
let fails = 0;
const check = (name, ok, extra) => { console.log((ok ? "PASS " : "FAIL ") + name + (ok ? "" : "  -> " + JSON.stringify(extra))); if (!ok) fails++; };
const where = async () => {
  const st = await req("stackTrace", { threadId: 1 });
  const f = st.body.stackFrames[0];
  return { file: f && f.source && f.source.name, line: f && f.line, name: f && f.name };
};

(async () => {
  try {
    const ini = await req("initialize", { adapterID: "samprbasic", pathFormat: "path", linesStartAt1: true, columnsStartAt1: true });
    check("capabilities: readMemory and writeMemory", ini.body.supportsReadMemoryRequest === true && ini.body.supportsWriteMemoryRequest === true, ini.body);
    const lr = await req("launch", { program: prog, stopOnEntry: true });
    check("launch ok", lr.success, lr);
    await waitEvent("initialized");
    const b0 = await req("setBreakpoints", { source: { path: prog }, breakpoints: [{ line: 9 }] });
    check("breakpoint verified", b0.body.breakpoints[0].verified, b0.body);
    await req("configurationDone", {});
    await waitEvent("stopped", 90000);
    await req("continue", { threadId: 1 });
    await waitEvent("stopped", 90000);
    const st = await req("stackTrace", { threadId: 1 });
    check("stopped at line 9", st.body.stackFrames[0] && st.body.stackFrames[0].line === 9, st.body);
    const sc = await req("scopes", { frameId: 1 });
    const names = sc.body.scopes.map((x) => x.name);
    check("scopes: VDP and Memory", names.includes("VDP") && names.includes("Memory"), names);
    const vdp = await req("variables", { variablesReference: sc.body.scopes.find((x) => x.name === "VDP").variablesReference });
    const vv = Object.fromEntries(vdp.body.variables.map((v) => [v.name, v]));
    check("VDP: SCREEN 2", vv["Screen"] && /SCREEN 2/.test(vv["Screen"].value), vdp.body.variables.slice(0, 4));
    check("VDP: registers R#0-R#46 and palette", vv["R#46"] && vv["R#1"] && vv["Palette 15"], Object.keys(vv).length);
    check("VDP: name table at 0x1800 with memory reference", vv["Name table"] && /0x1800/.test(vv["Name table"].value) && vv["Name table"].memoryReference === "vram:1800", vv["Name table"]);
    check("VDP: pattern table at 0x0000 and color table at 0x2000", vv["Pattern table"] && vv["Pattern table"].memoryReference === "vram:0" && vv["Color table"] && vv["Color table"].memoryReference === "vram:2000", [vv["Pattern table"], vv["Color table"]]);
    const mem = await req("variables", { variablesReference: sc.body.scopes.find((x) => x.name === "Memory").variablesReference });
    const mv = Object.fromEntries(mem.body.variables.map((v) => [v.name, v]));
    check("Memory: VRAM 128 KB and RAM", mv["VRAM"] && mv["VRAM"].value === "128 KB" && mv["VRAM"].memoryReference === "vram:0" && mv["RAM"].memoryReference === "ram:0", mem.body.variables);
    // array of bytes (DIM x(n) AS BYTE): shown with one byte per element
    const glob = await req("variables", { variablesReference: sc.body.scopes.find((x) => x.name === "Globals").variablesReference });
    const ga = glob.body.variables.find((v) => /^bb$/i.test(v.name));
    check("global byte array: 4 elements", ga && /4 elements/.test(ga.value), glob.body.variables);
    const els = await req("variables", { variablesReference: ga.variablesReference });
    check("byte array elements: bb(2) = 200", els.body.variables.length === 4 && els.body.variables[2].value === "200", els.body.variables);
    const ev = await req("evaluate", { expression: "bb(2)", frameId: 1, context: "watch" });
    check("evaluate bb(2) = 200", ev.success && ev.body.result === "200", ev);
    // VRAM written by the program (VPOKE 8192..8194)
    const rd = await req("readMemory", { memoryReference: "vram:2000", count: 4 });
    const bytes = Buffer.from(rd.body.data, "base64");
    check("readMemory VRAM at 0x2000 = AA 55 42", rd.success && bytes[0] === 0xaa && bytes[1] === 0x55 && bytes[2] === 0x42 && rd.body.address === "0x2000", rd);
    const rd2 = await req("readMemory", { memoryReference: "vram:2000", offset: 1, count: 2 });
    check("readMemory with offset", Buffer.from(rd2.body.data, "base64").equals(Buffer.from([0x55, 0x42])) && rd2.body.address === "0x2001", rd2);
    const rd3 = await req("readMemory", { memoryReference: "vram:1fffe", count: 8 });
    check("readMemory at the end of the VRAM: unreadable bytes", rd3.success && Buffer.from(rd3.body.data, "base64").length === 2 && rd3.body.unreadableBytes === 6, rd3);
    // write and read back
    const wr = await req("writeMemory", { memoryReference: "vram:3000", data: Buffer.from([1, 2, 3, 4]).toString("base64") });
    check("writeMemory VRAM", wr.success && wr.body.bytesWritten === 4, wr);
    const rd4 = await req("readMemory", { memoryReference: "vram:3000", count: 4 });
    check("written bytes read back", Buffer.from(rd4.body.data, "base64").equals(Buffer.from([1, 2, 3, 4])), rd4);
    const ram = await req("readMemory", { memoryReference: "ram:0", count: 3 });
    check("readMemory RAM", ram.success && Buffer.from(ram.body.data, "base64").length === 3, ram);
    const bad = await req("readMemory", { memoryReference: "nope", count: 4 });
    check("unknown memory reference is refused", bad.success === false, bad);
  } catch (e) {
    console.log("ERROR", e && e.message || e);
    fails++;
  }
  try { await req("disconnect", {}); } catch (e) { /* ignore */ }
  console.log(fails ? `${fails} FAILED` : "ALL PASSED");
  process.exit(fails ? 1 : 0);
})();
