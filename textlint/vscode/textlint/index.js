// Loads the textlint that mise installed, for the VS Code extension.
//
// textlint.nodePath cannot point at mise directly. The extension drops a module
// whose real path is not under nodePath, and mise's "latest" is a symlink to a
// folder named after the version.
const path = require("node:path");
const os = require("node:os");

module.exports = require(
  path.join(os.homedir(), ".local/share/mise/installs/npm-textlint/latest/node_modules/textlint"),
);
