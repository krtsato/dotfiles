// Open every Cmd-clicked http(s) link in herdr-web-browser beside the clicked
// pane (the plugin's own handler only takes local dev links). Other links,
// remote terminals and failures pass to the next handler / the usual opener.
import { exec } from "herdr";

/** @param {import("herdr").LinkClick} click */
export async function handleLink({ link, source }) {
  // Only local terminals: the browser runs on this machine.
  if (link.kind !== "url" || source.machine) return "pass";
  // Start the browser in the background: `open --show` waits up to 30 s for
  // the page to load, longer than a handler may take. Watch it for 2 s; if it
  // already failed, pass so the usual browser opens the link instead.
  // The browser picks the pane to open beside from HC_TERMINAL_ID.
  const script = 'command -v herdr-web-browser >/dev/null || exit 1; HC_TERMINAL_ID="$1" nohup herdr-web-browser open "$2" --show >/dev/null 2>&1 & pid=$!; sleep 2; if kill -0 "$pid" 2>/dev/null; then exit 0; fi; wait "$pid"';
  try {
    const r = await exec("sh", ["-c", script, "browser-link", source.terminal, link.url], { timeout: 5000 });
    return r.code === 0 ? "handled" : "pass";
  } catch {
    return "pass";
  }
}
