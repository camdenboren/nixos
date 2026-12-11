// nix-find: a single `nix_find` tool for locating already-installed nix
// packages. Agents should never `find /nix/store` (millions of files); these
// commands query the nix DB / manifests instead and finish in milliseconds.
//
// Modes:
//   profiles    — top-level entries of an installed profile (manifest read)
//   closure     — filter the full store closure of a profile/system
//   which       — resolve a command name to its /nix/store path
//   path-info   — metadata for one known store path
//   why-depends — dependency chain between two store paths
import { execFileSync } from "node:child_process";
import { existsSync, realpathSync } from "node:fs";
import { homedir } from "node:os";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";

const MAX_OUTPUT = 8000;
const MAX_LINES = 200;

/** params accepted by the `nix_find` tool (mirrors the Type.Object schema) */
type NixFindParams = {
	mode: "profiles" | "closure" | "which" | "path-info" | "why-depends";
	query?: string;
	path?: string;
};

/** one entry of a `nix profile list --json` manifest */
type ProfileEntry = {
	attrPath?: string;
	name?: string;
	version?: string;
	storePath?: string;
	storePaths?: string[];
};

function run(argv: readonly string[], input?: string): string {
	const [cmd, ...rest] = argv;
	if (!cmd) throw new Error("run: empty argv");
	const out = execFileSync(cmd, rest, {
		encoding: "utf8",
		input,
		timeout: 30_000,
		env: { ...process.env },
	});
	// strip ANSI escapes (e.g. nix why-depends trees) so output stays clean
	// biome-ignore lint/complexity/useRegexLiterals: the ESC char cannot appear in a regex literal (noControlCharactersInRegex)
	return out.replace(new RegExp("\\x1B\\[[0-9;]*m", "g"), "");
}

function profilesOutput(profile?: string): string {
	const args = ["nix", "profile", "list", "--json"];
	if (profile) args.push("--profile", profile);
	const parsed = JSON.parse(run(args)) as {
		elements?: ProfileEntry[] | Record<string, ProfileEntry>;
	};
	const els = parsed.elements;
	// nix >= 2.19 keys elements by profile name; older nix uses an array
	const entries: ProfileEntry[] = Array.isArray(els)
		? els.map((el, i) => ({
				name: el.attrPath ?? el.name ?? `#${i}`,
				version: el.version,
				storePath: el.storePath,
			}))
		: Object.entries(els ?? {}).map(([name, el]) => ({
				name,
				version: el.version,
				storePath: el.storePaths?.[0] ?? el.storePath,
			}));
	// nix profile list only shows top-level entries; installed packages are
	// often closure members without their own profile entry, so point at `closure` mode
	const body = entries
		.map((el) => [el.name, el.version, el.storePath].filter(Boolean).join("\t"))
		.join("\n");
	return body
		? `${body}\n(note: top-level profile entries only — use mode 'closure' to search all installed paths)`
		: body;
}

function closureOutput(root: string, query?: string): string {
	const all = run(["nix-store", "--query", "--requisites", root]).split("\n");
	const matching = query
		? all.filter((line) => new RegExp(query, "i").test(line))
		: all;
	return matching.join("\n") || `no closure paths match ${query} in ${root}`;
}

function clip(text: string): string {
	const lines = text.split("\n");
	const capped =
		lines.length > MAX_LINES
			? [
					...lines.slice(0, MAX_LINES),
					`... ${lines.length - MAX_LINES} more lines`,
				]
			: lines;
	const joined = capped.join("\n");
	return joined.length > MAX_OUTPUT
		? `${joined.slice(0, MAX_OUTPUT)}\n... (truncated)`
		: joined;
}

/** nix misinterprets non-store-path args as flake refs (e.g. `flake:ripgrep`),
 * so fail early with a clear message instead of a confusing nix error */
function requireStorePath(value: string | undefined, label: string): string {
	if (!value) throw new Error(`${label}: required`);
	if (!value.startsWith("/")) {
		throw new Error(
			`${label}: expected an absolute /nix/store path, got "${value}" — ` +
				"bare package names are misread as flake refs",
		);
	}
	return value;
}

/** several store paths can share a package name (different hashes/outputs), so a
 * bare name is only safe to use when the closure resolves it to exactly one path */
function resolveTarget(root: string, query: string): string {
	const all = run(["nix-store", "--query", "--requisites", root]).split("\n");
	const needle = query.toLowerCase();
	const matches = all.filter((line) => {
		const base = line.slice(line.lastIndexOf("/") + 1);
		return base.toLowerCase().includes(needle);
	});
	if (matches.length > 1)
		throw new Error(
			`why-depends: "${query}" is ambiguous — ${matches.length} store paths under ` +
				`${root} match it. Re-run mode 'closure' and pass one exact path:\n` +
				matches.slice(0, MAX_LINES).join("\n"),
		);
	const [target] = matches;
	if (!target)
		throw new Error(
			`why-depends: no closure path under ${root} matches "${query}"`,
		);
	return target;
}

function defaultClosureRoot(): string {
	if (existsSync("/run/current-system")) return "/run/current-system";
	return `${homedir()}/.nix-profile`;
}

export default function (pi: ExtensionAPI) {
	pi.registerTool({
		name: "nix_find",
		label: "Nix Find",
		description:
			"Locate already-installed nix packages by querying the nix DB/manifests " +
			"(never scan /nix/store with find). Modes: 'profiles' (top-level profile " +
			"entries), 'closure' (filter a profile/system closure by pattern), " +
			"'which' (resolve a command to its store path), 'path-info' (metadata for " +
			"one store path), 'why-depends' (dependency chain between two store paths).",
		promptSnippet:
			"Locate already-installed nix packages by querying the nix DB/manifests (never scan /nix/store with find)",
		promptGuidelines: [
			"Use nix_find to locate already-installed nix packages instead of scanning /nix/store with `find` (prohibitively slow); modes: `profiles` (installed profile entries), `closure` (filter a whole installed closure by pattern), `which` (resolve one command to its store path), `path-info` and `why-depends` (metadata and dependency chains).",
			"Use nix_find result paths when you need package contents: grep only inside a specific output path, never the store root.",
			"Resolve names via `closure` or `which` first to get an exact /nix/store path, then pass that path to `path-info` / `why-depends` — several store paths share a package name (different hashes/outputs) and ambiguous names are rejected.",
		],
		parameters: Type.Object({
			mode: Type.Union(
				[
					Type.Literal("profiles", {
						description:
							"list installed profile entries (name, version, store path)",
					}),
					Type.Literal("closure", {
						description:
							"list closure store paths matching `query` (case-insensitive regex)",
					}),
					Type.Literal("which", {
						description:
							"resolve `query` (a command name) to its /nix/store path",
					}),
					Type.Literal("path-info", {
						description:
							"show metadata for the store path in `query` (absolute /nix/store path)",
					}),
					Type.Literal("why-depends", {
						description:
							"show why `query` is installed, relative to `path` (a profile or system root; `query` may be a package name or a /nix/store path)",
					}),
				],
				{ description: "which lookup to perform" },
			),
			query: Type.Optional(
				Type.String({
					description: "search pattern, command name, or store path",
				}),
			),
			path: Type.Optional(
				Type.String({
					description:
						"profile or system root (default: /run/current-system or ~/.nix-profile)",
				}),
			),
		}),
		async execute(_toolCallId: string, params: NixFindParams) {
			const { mode, query, path } = params;
			let output: string;

			switch (mode) {
				case "profiles":
					output = profilesOutput(path);
					break;
				case "closure":
					output = closureOutput(path ?? defaultClosureRoot(), query);
					break;
				case "which": {
					if (!query) throw new Error("which: `query` is required");
					let bin: string;
					try {
						bin = run([
							"bash",
							"-c",
							'type -P -- "$1"',
							"nix-find",
							query,
						]).trim();
					} catch {
						throw new Error(
							`which: command '${query}' not found on PATH — ` +
								"try mode 'closure' with a package-name pattern instead",
						);
					}
					const target = realpathSync(bin);
					if (!target.startsWith("/nix/store/")) {
						throw new Error(
							`which: command '${query}' resolves outside /nix/store (${target})`,
						);
					}
					output = `${query}\t${bin}\n-> ${target}`;
					break;
				}
				case "path-info": {
					const target = requireStorePath(query, "path-info: `query`");
					output = run([
						"nix",
						"path-info",
						"--json",
						"--json-format",
						"1",
						target,
					]);
					break;
				}
				case "why-depends": {
					if (!query) throw new Error("why-depends: `query` is required");
					if (path !== undefined) requireStorePath(path, "why-depends: `path`");
					const root = path ?? defaultClosureRoot();
					let target = query;
					if (query.startsWith("/")) {
						if (query === root)
							throw new Error(
								"why-depends: `query` and `path` are the same store path — `path` must be a profile or system root",
							);
					} else {
						target = resolveTarget(root, query);
					}
					const tree = run(["nix", "why-depends", root, target]).trim();
					// nix prints just the target when it cannot trace a chain, which
					// reads like a valid one-node answer; say so instead
					if (tree.split("\n").filter((line) => line.trim()).length <= 1)
						throw new Error(
							`why-depends: no dependency chain from ${root} to ${target} — is ${target} in that closure?`,
						);
					output = tree;
					break;
				}
				default:
					throw new Error(`unknown mode: ${String(mode)}`);
			}

			return {
				content: [{ type: "text" as const, text: clip(output) }],
				details: {},
			};
		},
	});
}
