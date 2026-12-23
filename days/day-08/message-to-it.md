# Message to Farhan Ali, IT Manager

Write a short message (8 to 12 lines) to Farhan about what you found. It should be easy to say yes to.

**A good message:**

- Starts with thanks, and what you were doing.
- Gives each mismatch as a fact: what the guide says, what you saw, and how he can check it in one minute.
- Does not blame anyone. Guides get old.
- Asks one clear question for each mismatch.
- Asks for nothing more than you need (read-only, a test copy, an end date).

---

Hi Farhan,

Thank you for the IT guide — it let our claim-pull program connect to all four systems in a single day. While testing it against the live systems this week, we found three places where the guide and the systems no longer agree. Guides get old, so this is not a complaint — we just want to build on the right facts.

1. **Finance amount.** The guide says the CSV `amount` is in rupees, but the row for MM-POL-23310 shows 1845000 while the program paid Rs 18,450 — it looks like paise now. One-minute check: `grep MM-POL-23310 premiums_paid_2026-12-22.csv`. Is the amount stored in paise these days?

2. **Policy start in CustomerHub.** The guide says the copied `policy_start` always matches PolicyMaster, but for policy MM-POL-28807 (claim C-1208) CustomerHub shows 2021-10-01 while PolicyMaster shows 01/10/2026. One-minute check: open the same policy on both screens. Has the copy stopped syncing, and should we read policy dates from PolicyMaster only?

3. **PolicyMaster call limit.** The guide says 60 calls per minute for all users together, but our test script got 429 refusals from the 11th call, three runs in a row — so about 10 per minute. One-minute check: run `python3 check_limit.py`. What limit should we design our program for?

To keep building safely, could we get read-only API access, a test copy of the finance file, and an end date for that access? Happy to share our test script if that helps.

Thanks again,
Sruthi
