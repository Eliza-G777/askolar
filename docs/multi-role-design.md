# One person, several roles: design note (for your review)

Status: **a proposal. No rule, policy or function has been changed for it.** Phase 1 part (e) builds only what needs no rule change (the parent's child switcher and the linked-account switcher). The rest waits for your decision on this note.

## 1. What exists today

| Where | What it holds |
|---|---|
| `profiles.role` | **One** value per person: `student`, `teacher`, `admin`, `pending`, `parent`, `tutor` (and `educator` for an independent teacher). It decides almost everything. |
| `memberships` (`user_id`, `school_id`, `role`, `status`, `source`) | **Several** rows per person are allowed: `platform_admin`, `tutor`, `parent` (no school), `school_admin`, `teacher`, `student` (with a school). Rows with `source = 'role'` follow `profiles.role` automatically; `source = 'manual'` rows are extra (for example a teacher who is also a school admin). |
| `guardianships` | A parent linked to a child, with a status (`pending`, `active`, `revoked`). A child can have several parents. |

How much depends on the single `profiles.role` value (counted from the code, not estimated by feel):
- **Database:** `is_staff()`, `is_teacher_role()`, `my_role()` and about 150 policy and function lines in 17 migrations read `profiles.role`.
- **Website:** about 217 places in `apps/web/assets/js` compare `u.role` (menus, homes, page access).
- **App:** `Profile.role` drives the bottom bar, Home and the dashboards.

So today a person with two jobs can only be *one* thing at a time on the surface, even though `memberships` can hold several rows.

## 2. What people actually need

1. A **parent who is also a teacher** (very common in schools): sees the Family page as a parent and the Classes page as a teacher, but never their own child's data through the teacher screens.
2. A **teacher who is a school admin**: already works, because `school_admin` is a membership (the screens check it).
3. A **tutor who is also a student or parent**: for example a university student tutoring and enrolled in a course.
4. A **person with two accounts today** (a parent account and a teacher account, because they could not have both): wants to switch without typing passwords.

## 3. Options

**Option A: linked accounts only (what part (e) builds).** Two separate accounts, linked on one device, with a switcher. No rule changes. Both accounts keep their own data and their own single role. Weakness: two passwords, two profiles, duplicate records.

**Option B: several roles on one account, one *active* role at a time.** `memberships` becomes the source of truth for *what a person may be*; a new "active role" decides *what they are acting as right now*. Everything that reads `profiles.role` today reads the active role instead. The person switches in the account menu.

**Option C: several roles at once, no switching.** The union of permissions. Simplest to explain, but a teacher who is also a parent would see staff powers over children in the same school while looking at their own child. That mixes duties and is the main child-safety risk. **Not recommended.**

**Recommendation: A now, then B.** B keeps the "acting as" boundary that makes the privacy and child-safety rules easy to test.

## 4. How B would work (nothing here is built)

**Data**
- Keep `profiles.role` as the person's **primary** role. Nothing breaks if the new parts are missing.
- Add `profiles.active_role text null` (null means "my primary role"), with a check that it is one of the person's active memberships or the primary role.
- A helper `my_active_role()` returns `coalesce(active_role, role)` after checking the membership still exists and is `active`. If the check fails it falls back to the primary role (so a removed membership can never be kept alive by a stale value).
- A function `set_my_active_role(text)` (security definer, own row only, checks the membership). The person can only choose among roles they hold.

**The migration of the rules (the dangerous part)**
- `is_staff()`, `is_teacher_role()`, `my_role()` and the policies that read `profiles.role` are changed **one family at a time** to read `my_active_role()`. Each family gets SQL tests that prove both directions: the role that should have access has it, and the person's other role does not leak into it.
- No policy is loosened. A person acting as a parent has *exactly* the powers of a parent account, even if they also hold a teacher membership.
- Rollback: because `active_role` is null for everyone at first, deploying the helper and the column changes nothing. Each rule family is switched in its own migration, so one family can be reverted without the others.

**Session**
- The active role lives in the database row, not in the browser, so it cannot be forged by editing local storage, and the phone and the website agree.
- A role switch is logged in `audit_log` (who, from, to).

**Screens**
- Account menu: "Acting as: Teacher / Parent" with a switch. Home, the bottom bar and the product menus follow the active role (they already follow the role; they would read the active one).
- The app and the website read the same value, so both change together.

## 5. The cases that need a rule written down before any code

| Case | Proposed rule |
|---|---|
| Teacher whose own child is in their class | As a teacher: sees only what staff may see (no extra access to their own child). As a parent: sees their child through guardianship only. The two screens never mix. |
| Student who becomes a teacher later | Student membership ends (`ended`); data stays with the person. A student membership and a teacher membership at the **same school** at the same time is refused. |
| Tutor and parent | Allowed. Under-18 booking approval (D2) stays tied to the **parent** role and the guardianship, never to the tutor role. |
| Platform admin | Stays a single, explicit role. An admin never acts as another role by switching; they use their own tools. |
| A person under 18 | May hold `student` only (and later `parent` is refused). The age band already exists (`set_age_band`); the rule would check it. |
| Removing a role | Ending a membership clears `active_role` if it points at it, in the same statement. |

## 6. Linked accounts (Option A) and how part (e) will do it

- **App (built, for the first release):** the person adds another account by signing in to it once. The app remembers **only the username, the name and the role** of each account that has signed in on the phone (five at most, newest first). **No password and no login token is stored.** "Switch" signs out and opens the sign-in form with that username filled in, ready for the password; "Add another account" opens an empty form that lists the accounts on the phone; "Remove" forgets one. This is the same as the website's proposal below, so the two behave alike.
- **App, later and only if you ask for it:** keep each account's session in the phone's secure storage (Keychain or Keystore) so switching needs no password. That is more convenient and a real security trade (a lost, unlocked phone then holds several logins), so it needs your decision, a screen lock check, and a way to remove all of them at once. Nothing in the app stores a session today.
- **Website:** supabase-js keeps one session. Keeping several refresh tokens in the browser would put every account at risk of anything that can read local storage, so the website will **remember the usernames only** and ask for the password when switching, unless the person turns on "keep me signed in on this device" for that account. This is weaker than the app on purpose.
- **Not linking proof beyond the password:** two accounts are linked by the person proving they hold both; no email address or phone number is compared.

## 7. What I need from you

1. Do you agree with **A now, then B** and the cases in section 5? (In particular: teacher and own child; student and teacher at the same school.)
2. Should the website's linked accounts stay **usernames only with a password prompt**, as proposed, or do you want "keep me signed in" offered? (More convenient, less safe on shared computers.)
3. Do you want B in this roadmap (Phase 3 or later), or should it wait until after the first store release?

## 8. Tests that would be written first (for B)

- A person with `parent` and `teacher` memberships, acting as `parent`: cannot read class rosters, cannot mark work, can read their child.
- The same person acting as `teacher`: cannot read the child through the parent path.
- `set_my_active_role` refuses a role the person does not hold, a suspended membership and a role of another person.
- A removed membership cannot be reused through a stale `active_role`.
- Every existing SQL test still passes with `active_role` null everywhere (nothing changes for anyone who never switches).
