# Development log

How YASH was shaped, conversation by conversation. It was built by voice-directing Claude Code, with the designer reviewing on a real iPhone. This is a cleaned-up summary of the requests and decisions, not the raw transcript, which is left out because it holds private details.

## Principles set along the way
- Short, plain replies; say what was and was not verified.
- Never hardcode API keys; never touch medicine or dosage data; deletes need confirmation.
- Try designs freely. If it is not liked, go back to the previous design.
- Keep personal data private; location is rounded before any request.

## Timeline of requests and what came of them
1. **Streak line follows the tab.** Tasks, Saved, Bad and Good each show their own message.
2. **Tasks redesign.** Slim summary row; Today and Tomorrow styled like the Week board day panel; tap a day to expand.
3. **Bottom bar.** Habits | Roadmaps capsule with a sliding white pill and a light glass look. Heart icon only here; the card check stays a tick.
4. **Habit cards.** Yellow outline when done, yellow streak chip, brighter heatmap square for today. Detail view cleaned up with a "Plan the week" button.
5. **Roadmaps.** White square with a blue brush, translucent card, progress, dates and deadline chip. Detail has a pinned header, a visible scroll bar and opens on the active step. Pasting a ChatGPT roadmap keeps each step's links.
6. **Ambience.** Natural, non-uniform rain; fireflies as their own calming mode.
7. **Morning ritual.** Shown after "Let's go": editable steps, "Go ahead" after about six seconds, quick access from the sun button.
8. **Yash menu.** Dark translucent panel matching the + menu; colours, ambience and "Reset everything" with Undo.
9. **Splash.** The dog was removed; the quote sits in the centre.
10. **Publishing.** Public GitHub repo and a Vercel showcase page.

## Ideas not built yet
Home-screen widget (JSON snapshot in an App Group), Instagram share extension, YouTube sync, AI research on roadmap steps.
