// Open Cmd-clicked local dev server links (localhost, 127.0.0.1, *.localhost, LAN)
// in herdr-web-browser beside the clicked pane. Same pattern as the plugin's
// own link handler (herdr-plugin.toml, local-dev-server); other links pass.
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
