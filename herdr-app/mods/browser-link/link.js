// Open every Cmd-clicked http(s) link in herdr-web-browser beside the clicked
// pane (the plugin's own handler only takes local dev links). Other links,
// remote terminals and failures pass to the next handler / the usual opener.
import { exec } from "herdr";

export async function handleLink({ link, source }) {
  // Only local terminals: the browser runs on this machine.
  if (link.kind !== "url" || source.machine) return "pass";
  try {
    // The browser picks the pane to open beside from HC_TERMINAL_ID.
    const r = await exec("env", [`HC_TERMINAL_ID=${source.terminal}`, "herdr-web-browser", "open", link.url, "--show"], { timeout: 25000 });
    return r.code === 0 ? "handled" : "pass";
  } catch {
    return "pass";
  }
}
