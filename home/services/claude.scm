(define-module (services claude)
  #:use-module (gnu home services)
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:export (claude-service))

;; Declarative Claude Code settings, shared by every machine that runs this
;; home configuration.  They are installed as
;; ~/.config/claude-code/settings.json and handed to the CLI with
;; `--settings' by scripts/claude-guix.scm.  Flag settings sit above the
;; user settings in precedence, so they win over ~/.claude/settings.json,
;; which stays mutable for the state Claude Code writes itself (theme,
;; effort, accepted dialogs).
;;
;; Checked against Claude Code 2.1.282 (2026-09-25).
;;
;; - $schema: the published JSON schema, for editor completion and
;;   validation.  It may lag behind the newest releases, so a warning on a
;;   freshly documented key does not mean the file is wrong.
;; - CLAUDE_CODE_SUBAGENT_MODEL: subagents, teammates and workflow agents
;;   default to Sonnet instead of inheriting the (expensive) main model.
;;   Since 2.1.251 this is only a default: a model Claude passes when it
;;   spawns the agent and a `model' field in the agent definition both win,
;;   so a per-agent choice stays possible.  CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1
;;   (2.1.257+) would restore the old behaviour of overriding both.
;; - No permissions block: subagents start without a prompt.  An `ask'
;;   rule for Agent would prompt even under --dangerously-skip-permissions,
;;   because explicit ask rules win over every permission mode, including
;;   bypassPermissions.  (Allow rules have no effect in that mode; deny rules
;;   always apply.)
;; - attribution: empty strings hide the Co-Authored-By commit trailer and
;;   the "Generated with Claude Code" PR line; sessionUrl false drops the
;;   Claude-Session trailer cloud and Remote Control sessions add.  With
;;   this set the CLI never even asks the model to add attribution.  The
;;   commit-msg hook in services/git.scm is the backstop.
;; - cleanupPeriodDays: Claude Code deletes session transcripts after 30
;;   days of inactivity by default.  The transcripts are the only record of
;;   dictated prompts and are analysed later (speech feedback), so keep them
;;   for ten years.  Never 0: that disables transcripts altogether.
;; - hooks.UserPromptSubmit: scripts/speech-practice-hook.scm hands the
;;   model filler counts for dictated prompts and draws practice rounds
;;   (rule "Sprechfeedback" in .agents/AGENTS.md).  It runs from the
;;   checkout, like voice-dictate.scm; without the checkout or Guile the
;;   command ends silently, so a prompt is never blocked.
(define claude-settings
  (plain-file
   "claude-code-settings.json"
   "{
  \"$schema\": \"https://json.schemastore.org/claude-code-settings.json\",
  \"cleanupPeriodDays\": 3650,
  \"env\": {
    \"CLAUDE_CODE_SUBAGENT_MODEL\": \"sonnet\"
  },
  \"attribution\": {
    \"commit\": \"\",
    \"pr\": \"\",
    \"sessionUrl\": false
  },
  \"hooks\": {
    \"UserPromptSubmit\": [
      {
        \"hooks\": [
          {
            \"type\": \"command\",
            \"command\": \"test -f $HOME/Projects/System/scripts/speech-practice-hook.scm && guile --no-auto-compile -s $HOME/Projects/System/scripts/speech-practice-hook.scm; exit 0\",
            \"timeout\": 5
          }
        ]
      }
    ]
  }
}
"))

(define claude-service-type
  (service-type
   (name 'claude-code)
   (extensions
    (list
     (service-extension home-xdg-configuration-files-service-type
                        (lambda (_)
                          `(("claude-code/settings.json" ,claude-settings))))))
   (default-value #f)
   (description "Install declarative Claude Code settings.")))

(define (claude-service)
  (service claude-service-type))
