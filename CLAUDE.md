# Gram Trinkets: notes for Claude

Jonathan is not technical: keep reports short and plain. Same family as Gram Frames (jonathanwehman/gramframes) and Gram Combat (jonathanwehman/gramcombat): copy their look (dark grey, thin black borders, Expressway, pink ff4fa3).

## Every build / release
1. Bump `## Version:` in `GramTrinkets/GramTrinkets.toc`, `ns.version` in `GramTrinkets/Core.lua`, the `Version` line in `README.md`. Add a `CHANGELOG.md` entry.
2. Update `images/gramtrinkets-preview.png` when the look changes (real game icons only).
3. Rebuild the zip from the repo root: `rm -f GramTrinkets.zip && zip -qr GramTrinkets.zip GramTrinkets -x '*.ttf' '*.otf' '*Expressway*'` and check `unzip -l` has no font files. Expressway is a paid font: never commit or zip it.
4. Commit as `Jon <jonathan.wehman@gmail.com>`, push to main, check the live zip, then run "Upload to CurseForge" (`curseforge.yml`) (CurseForge project 1845221, https://www.curseforge.com/wow/addons/gram-trinkets; CF_API_TOKEN repo secret added Dec 2026).
5. Remind Jonathan: GitHub-download users replace the folder in `_forever_\Interface\AddOns`, then /reload.
