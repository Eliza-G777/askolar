# Supademy's own starter content

What a new visitor finds on the first day, all written by Supademy: five free courses (23 lessons, four practice tests), a class with
three lab challenges, a club, a competition in three rounds, a maths quiz, two news items and a tutor page for the Supademy team.
There are no invented people, schools, scores, reviews or prizes.

| File | What it does |
|---|---|
| `supademy_starter.sql` | **CHANGES THE DATABASE** you run it on: adds the content. Nothing runs it by itself. Running it again adds only what is missing. |
| `supademy_rounds.sql` | **Not here, and never will be.** It holds the questions and answers of the competition rounds and opens them. The team keeps it outside this public repository. |
| `remove_supademy_starter.sql` | **CHANGES THE DATABASE**: takes it all out again, with what people did in it (progress, results, posts, entries). |

Change the words in `tools/starter/content.py`, then run `python3 tools/starter/build.py`. The test is `backend/tests/sql/starter_content_test.sql`.

The questions, the lab goal and the answers of the competition are read from a private file:
`python3 tools/starter/build.py --answers <private file>.json` writes `supademy_rounds.sql` beside that file. Its shape is the one of
`backend/tests/content/example_answers.json`, which is made up for the tests. `tests/tools/round_keys_test.mjs` fails when an answer of a real round is in the repository.

## After loading it

- **The class** has a random code, shown to the admin on the class page. Its members see each other's full name and grade, so give the
  code only to students you know. Never print it on a public page.
- **The competition** is a draft until `supademy_rounds.sql` is run, and starts at that moment: a quiz for 21 days, a lab round, then a project round that a person
  must judge with the rubric. The organizer publishes the results of each round.
- **The tutor page** is added only if an account with the username `supademy.tutor` exists, signed up as a tutor. It goes through the
  usual checks in Admin → Tutors before families see it, and someone must answer the requests it gets. After it is approved, run the file
  once more to publish its free course.
