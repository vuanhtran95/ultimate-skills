# ultimate-skills

Personal [Claude Code](https://code.claude.com) skills, packaged as a plugin marketplace with **one plugin per project**.
A project's plugin is enabled only in that project, so its skills never show up anywhere else.

| Plugin | Scope | Install with |
| --- | --- | --- |
| `general` | every project | default (user) scope |
| `next-deal` | `~/git/next-deal-workspace` (next-deal and next-deal-ai) | `--scope local`, from the workspace root |
| `<project>` | one project | `--scope local`, from that project's root |

## Set up

```bash
# once per machine
git clone https://github.com/vuanhtran95/ultimate-skills.git ~/git/ultimate-skills
claude plugin marketplace add ~/git/ultimate-skills

# skills shared by every project
claude plugin install general@ultimate-skills

# skills for one project, from that project's root
cd ~/git/<project> && claude plugin install <project>@ultimate-skills --scope local
```

`--scope local` writes `enabledPlugins` to the project's `.claude/settings.local.json`, which is not committed.
Git worktrees of the same repo pick it up from the main checkout.

Check with `claude plugin list` (scope and enabled state) or `/skills` inside a session.

## Edit a skill

The plugins load in place from this folder: edit, then start a new session or run `/reload-plugins`. No version bump needed.

## Add a skill

```
<plugin>/skills/<skill-name>/SKILL.md      # frontmatter: name, description
<plugin>/skills/<skill-name>/references/   # optional docs the skill reads
<plugin>/skills/<skill-name>/scripts/      # optional scripts the skill runs
```

- In `SKILL.md`, refer to the skill's own files with `${CLAUDE_SKILL_DIR}`, and to a sibling skill with `${CLAUDE_SKILL_DIR}/../<other-skill>/`.
- `references/` and `scripts/` are not substituted, so use the absolute path `~/git/ultimate-skills/<plugin>/skills/...` there.
- Give skills in a project plugin a project prefix (`<project>-do-ticket`) so names stay unique.
- With `name` set in the frontmatter, both `/<skill-name>` and `/<plugin>:<skill-name>` work.

## Add a project

1. Create the plugin:
   ```bash
   mkdir -p <project>/.claude-plugin <project>/skills
   echo '{ "name": "<project>", "description": "Skills for <project>" }' > <project>/.claude-plugin/plugin.json
   ```
2. Add `{ "name": "<project>", "source": "./<project>" }` to `plugins` in `.claude-plugin/marketplace.json`.
3. Validate: `claude plugin validate . && claude plugin validate ./<project>`
4. From the project's root: `claude plugin marketplace update ultimate-skills && claude plugin install <project>@ultimate-skills --scope local`

## Public repo

This repository is public. Keep secrets, passwords, tokens, internal hostnames and anything belonging to an employer out of it.
Put work skills in a private repo with the same layout instead.
