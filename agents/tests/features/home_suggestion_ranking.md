# Home Suggestion Ranking Test Plan

## Scope

The Home "suggested meal" card is chosen by `HomeSuggestionRanker`
(`lib/features/home/data/services/`), called from `InMemoryHomeRepository`.
No backend, Firebase, Supabase, or `pubspec.yaml` change.

Score: meal slot for the current hour (+30; recipes without meal types +10),
fits the calories left (+20; far over −40; none left → lighter first), covers
the missing protein (up to +20), eaten in the last 3 days (−50). Ties keep the
catalog order. "Swap" cycles through the top 8.

## Verification cases

1. A recipe for the current slot beats a bigger-protein one for another slot.
2. A recipe far over the calories left ranks below one that fits.
3. More of the missing protein ranks higher, capped at what is missing.
4. A recipe logged in the last days is not suggested first.
5. With no calories left, lighter recipes come first.
6. A recipe without meal types is neither favored nor excluded.
7. The card text is honest: "Covers your remaining…", "Adds N g of your
   remaining…", or says the recipe is more than the calories left.

Executable tests: `test/features/home_suggestion_ranker_test.dart`.
