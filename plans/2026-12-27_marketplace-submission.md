# Submitting the bundle to the Prusa Plugin Marketplace

Status: answered by Erik on 2026-12-27 (see the end); the repository side is built,
the author id is in the manifest and the namespace is proven.

## What Prusa asks for

Read on 2026-12-27 from Prusa's own pages; the Marketplace calls itself a beta, so
check again before the release.

- <https://plugin-marketplace.prusa3d.com/docs> (`/docs/bundle`, `/docs/namespaces`,
  `/docs/github-actions`, `/docs/publish-from-console`) and `/become-author`
- <https://github.com/prusa3d/plugin-marketplace-publish> (the publishing action)
- <https://github.com/prusa3d/plugin-marketplace-example> (a template repository)

**Author.** Sign in at plugin-marketplace.prusa3d.com with a Prusa Account and use
*Become an author* (a display name; bio and link optional). The *Profile* page then
shows an author id, which goes into `manifest.json` as `author`. The examples show a
UUID-shaped string.

**Plugin id.** Lower-case reverse DNS; "never changes". It must lie in a namespace the
author has proven:

- a domain: the console shows a TXT record to add at
  `_prusa-plugin-marketplace.<domain>`, then *Verify*; or
- `io.github.<account>.*`, proven by the first release published from GitHub Actions
  in a repository of that account.

Ids containing "prusa" are reserved.

**Signing key.** An RSA key of 2048 bits or more in PEM form. The public key is
registered in the author console under *Signing keys*; the private key is a GitHub
secret, by convention `PRUSA_SLICER_PLUGIN_MARKETPLACE_SIGNING_KEY`, "ideally in a
GitHub environment".

    openssl genpkey -algorithm RSA -out private_key.pem -pkeyopt rsa_keygen_bits:2048
    openssl rsa -pubout -in private_key.pem -out public_key.pem

**Trusted publisher.** Per plugin, in the author console: the plugin id, the
repository (`owner/name`), the workflow file's name (`release.yml`) and, optionally, a
GitHub environment. The action proves the run's identity with an OIDC token; a run
from another repository, workflow file or environment is refused.

**Workflow.** `on: release: types: [published]`, `permissions: contents: read` and
`id-token: write`, then `prusa3d/plugin-marketplace-publish@v1` with `path` (the bundle
folder) and `private-key`. Other inputs: `channel` (empty: beta for a GitHub
pre-release, else stable), `changelog` (empty: the release's text), `check-version`
(the tag must end with the manifest's version) and `dry-run` (build and sign, no
upload). The action writes `manifest.txt` (a SHA-256 per file) and `manifest.sig`
itself and refuses a folder holding a symbolic link or a private key.

**Bundle.** Only `.lua`, `.json`, `.stl`, `.svg`, `.png`, `.md` and `.txt` files (plus
`manifest.sig`); 32 MB at most.

**Manifest.** Required: `id`, `name` (160 characters at most), `version` (semantic;
every release needs a new one), `author`, `license`, `min_slicer_version`,
`required_apis`. Optional: `max_slicer_version`, `description` (Markdown), `category`,
`web`, `repo`, `permissions`, `platforms`. Name and description are taken from the
manifest at the first release; later edits happen in the console.

**Review.** Upload checks (author id, signature, namespace), then an isolated scan
("allowed files only, no malware, nothing suspicious in the Lua code") and an automatic
review by an AI model against the Marketplace's policy. The release is then public with
an "Unverified" badge; a person may later mark a version "Trusted". How long this takes
is not stated, and the policy's text was not found.

## Where this repository stands

| Asked for | Here | |
| --- | --- | --- |
| Allowed file types, no links, under 32 MB | 14 `.lua`, 1 `.json`, 1 `.stl`, 3 `.svg`, 2 `.txt`; no links; 336 KB | ready |
| Id: lower-case reverse DNS | `build.erik.ultimate-calibration` | ready |
| Id in a proven namespace | `build.erik.*` needs a TXT record on `erik.build` (the domain resolves; whether it is Erik's is question 1) | **open** |
| `author` is the author id | `"erik"` | **open**: needs the id from the Profile page |
| `license` | `OCL v1.1 + SWAtt v1`. The docs give `MIT` and `AGPL-3.0` as examples and state no rule. The derivative is listed with this exact string. The slicer's own `plugin sign` would warn about it (alpha12 source), but the action signs with OpenSSL | likely fine, unproven |
| `version`, `min_slicer_version`, `required_apis` | `0.13.0`, `3.0.0-beta1`, `project.plugin 1.0.0` | ready |
| `description` (shown in the catalogue) | "Calibration plugins ported from OrcaSlicer" | worth rewriting, see below |
| `repo` | absent | to add |
| Tag ends with the version; a published GitHub release starts the upload | `release.sh` tags `v<version>`, pushes and creates the release | ready |
| Workflow `.github/workflows/release.yml` | absent | to add |
| Signing key, secret, trusted publisher | none | Erik, in the browser |

## Order of work

Erik, in a browser (these need his accounts and hold a credential):

1. Become an author; note the author id.
2. Prove the namespace (question 1).
3. Make the key pair, register the public key, store the private key as the GitHub
   secret. The private key should exist nowhere else afterwards.
4. Add the trusted publisher: the plugin id, `erikbuild/ultimate-calibration-ps`,
   `release.yml`, and the environment if one is used (question 2).

Claude, in this repository, once the answers are in:

5. `manifest.json`: the author id, the new description, `repo`.
6. `.github/workflows/release.yml` as Prusa's README shows it, with this bundle's
   folder as `path`, and a manual `workflow_dispatch` run that sets `dry-run`, so the
   signing can be rehearsed without an upload.
7. A test that keeps the bundle publishable: only the allowed file types, no links,
   every required manifest field present, the id lower-case and equal to the folder.
8. README: installing from the Marketplace.

Then, each needing Erik's yes: push `main`, run the dry run, and cut the release with
`release.sh`.

**Proposed description** (Markdown, shown in the catalogue):

> Calibration prints generated inside PrusaSlicer: PA Pattern, Flow Ratio, Retraction,
> Max Volumetric Speed and a Temp Tower, plus the Voron test cube. Each tool reads the
> printer, nozzle and filament of the tool it prints with. Ported from OrcaSlicer's
> calibration tests.

## Questions for Erik

1. **Is `erik.build` yours?** If so the id stays and step 2 is one TXT record. If not,
   the id has to become `io.github.erikbuild.ultimate-calibration` before the first
   release, because it can never change afterwards. That renames the folder again.
2. **A `release` environment with you as required reviewer?** Each publish then waits
   for your click in GitHub, and the signing key is readable only by that environment.
   Recommended: yes. It costs one click per release.
3. **Which version goes up first: 0.13.0 as it stands, or 1.0.0?** The derivative is
   listed at 1.0.9.
4. **First upload to the beta channel?** A GitHub pre-release goes to beta, which lets
   the review run before stable users see it. Recommended: yes, then a normal release.

## Erik's answers, 2026-12-27

"1) yes it's my domain, I control DNS.  2) yes 3) 2.0.0 4) yes"

1. The id stays `build.erik.ultimate-calibration`; the namespace is proven with a TXT
   record on `erik.build`.
2. The workflow runs in a `release` environment with Erik as required reviewer; the
   signing key is that environment's secret, and the trusted publisher names it.
3. The first Marketplace version is 2.0.0.
4. The first upload goes to the beta channel, as a GitHub pre-release.

**What follows from 3 and 4 together.** The Marketplace refuses a version it already
has, and Prusa's pages name no way to move a version from beta to stable. So the beta
needs a version of its own: the manifest says `2.0.0-beta.1` for the pre-release and is
bumped to `2.0.0` for the stable release. `release.sh` marks the GitHub release a
pre-release whenever the version carries a pre-release part, so the channel follows the
version and cannot be picked wrongly by hand. Prusa's pages do not say whether a
version such as `2.0.0-beta.1` is accepted (they say "semantic version"); a refusal is
reported at upload and publishes nothing.

**The manual dry run** (`workflow_dispatch`, always with `dry-run`) is this plan's own
addition: Prusa's README shows only the release trigger. It works; see "Dry run" below.

**Left for later.** The README's "install from the Marketplace" part waits until the
listing exists.

## Author id and namespace, 2026-12-27

Erik became an author and gave his author id; `manifest.json` carries it as `author`,
and `tests/test_marketplace_ready.py` refuses a display name there. The slicer uses
the same field when it installs a signed bundle: it looks up that author's public key
by this id (alpha12 source, `PluginRegistry::install`).

Erik also reported the namespace done: the TXT record at
`_prusa-plugin-marketplace.erik.build` is published.

## Dry run, 2026-12-27

With Erik's yes: `main` pushed, and the GitHub environment `release` created with him
as the only required reviewer. Self-review is allowed, because he both cuts and
approves a release; there is no branch rule, because a release run's ref is the tag.
Erik made the key pair, registered its public half and stored the private key as the
environment's secret.

The manual run of `release.yml` on `main` waited for his approval, then passed. The
action's log: `Plugin build.erik.ultimate-calibration 2.0.0-beta.1`, the 21 bundle
files, `Signed with key 45e4666b...`, a zip of 89 KB, `Dry run: not uploading.` The
version check (`check-version: true`) did not object to a run without a tag.

Not shown by a dry run: the upload itself, so the trusted publisher, the namespace
check, whether `2.0.0-beta.1` and the licence string are accepted, and the review.

Left: the trusted publisher in the Marketplace console (Erik), then `./release.sh` on
his yes. The GitHub release's text is what the Marketplace shows as the changelog,
because the workflow passes no `changelog`.

## Release notes per version, 2026-12-27

Approved by Erik ("yes"): `release.sh` takes the release's text from a notes file per
version instead of a fixed install line, because the Marketplace shows that text as
the version's changelog.

- The notes of a version live in `release-notes/<tag>.md`, for example
  `release-notes/v2.0.0-beta.1.md`, outside the bundle folder.
- `release.sh` passes that file to `gh release create --notes-file`. Without a notes
  file for the manifest's version it stops before tagging, naming the missing file.
- `tests/test_release_script.py`: the release gets the text of that version's file;
  without the file nothing is tagged or released.
- `tests/test_marketplace_ready.py`: the manifest's version has notes, so a version
  bump without notes shows in the suite and not only at release time.
- The fixed line about unzipping the bundle leaves the release text; the README keeps
  the install steps.

## Icon and listing image, 2026-12-27

Erik asked whether the plugin can have an icon.

- **In the slicer: no.** The manifest fields the slicer reads are `id`, `name`,
  `version`, `author`, `license`, `description`, `category`, `min_slicer_version`,
  `max_slicer_version`, `repo` and `web` (alpha12 source, `PluginBundle.cpp`); the
  beta1 binary holds no icon string for plugins, and the Plugins menu is text.
- **In the Marketplace: one image per listing, undocumented.** Prusa's docs name no
  icon field and no icon file. Another listing (QR Code Generator) shows an image
  that the Marketplace serves from its own storage and that is in neither that
  plugin's bundle nor its manifest, so it was uploaded in the author console. The
  catalogue card shows a centred 8:5 cut of it, 640 x 400.

Made, outside the bundle: `images/icon.svg` and `.png` (1024 square) and
`images/marketplace/1-listing.svg` and `.png` (1280 x 800, so the card cuts nothing off).
The mark is a pressure advance sweep in the colours of the slicer's preview legend:
five chevrons whose corners go from bulging through crisp to gapped, the crisp one
marked on the scale below. The lettering is DIN Alternate, a macOS system face; the
PNGs are rendered from the SVGs with `sips -s format png`.

## Published to the beta channel, 2026-12-27

With Erik's go-ahead, `./release.sh` cut the GitHub pre-release `v2.0.0-beta.1`; the
publishing run waited for his approval and then passed. Its log ends with "Published
build.erik.ultimate-calibration 2.0.0-beta.1 to the beta channel; it is waiting for
review". So the upload accepted the trusted publisher, the namespace, the version
`2.0.0-beta.1` and the licence string.

The public page <https://plugin-marketplace.prusa3d.com/plugins/build.erik.ultimate-calibration>
answered at once: "Unverified", version 2.0.0-beta.1 under "beta", a download, and
the release notes as the changelog.

Left: the listing image (Erik, in the author console), the README's "install from the
Marketplace" part, an install from the Marketplace inside the slicer as a check, and
the stable release: bump the manifest to `2.0.0`, add `release-notes/v2.0.0.md`, run
`./release.sh`.

## Listing screenshots, 2026-12-27

The author console's plugin page has an *Images* part, which settles how a listing
gets its pictures: PNG, JPEG or WebP, up to 5 MB each and 8 in all, re-encoded and
checked before they appear; the first shown image is the thumbnail; no text with
links, QR codes or advertising.

`images/marketplace/` holds the eight in upload order: the listing image, one sliced
preview per tool (PA Pattern, Flow Ratio, Retraction, Max Volumetric Speed, Temp
Tower, Voron Cube) and the Flow Ratio dialog. The previews were made on beta1 in a
scratch instance on an XL+ with five tools, each tool run with its defaults, sliced,
shown by feature type (the Temp Tower by temperature, Max Volumetric Speed by speed)
and cut to the 3D view, so no printer name or account shows. Flow Ratio is a close-up
of four coupons, so the Archimedean chords of the top layer show. 1240 x 930, JPEG.

## Listing description, 2026-12-27

Erik asked for quick notes in the description, as the derivative's listing has, and
for the handle and the need to press Slice to be explained. The manifest's
`description` now opens with the same summary paragraph (the catalogue shows its
start) and adds three short parts: how to use (empty plate, Run, Slice, Preview, and
why only a handle shows until slicing), the tools in a line each, and what to know
before printing (bed fields, tool numbering, what Max Volumetric Speed changes, the
empty plate, the text object on failure), with a link to the README.

`tests/test_marketplace_ready.py` keeps the words about Slice and the handle in it.
Checked on beta1 in a scratch instance: the bundle loads with this manifest.

The Marketplace takes name and description from the manifest only at a plugin's
first release, so the live listing changes when Erik pastes the text into the
console's description field.
