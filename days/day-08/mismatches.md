# Where the IT guide and the systems do not match

The IT guide has three mistakes. We found the first one together in class. Find the other two this afternoon.

For each one, write what the guide says, what you saw (with the command you ran), and what would go wrong if we trusted the guide.

## Mismatch 1: the finance amount (found in class)

- **The guide says:** the `amount` column is the premium received **in rupees** (for example `14800`).
- **What I saw (and the command):** `grep MM-POL-23310 finance-drop/premiums_paid_2026-12-22.csv` shows `MM-POL-23310,2026-27,1845000,10/06/2026,FP-88103`. The raw number is `1845000`, and only after the program divides by 100 (`int(r['amount']) // 100`) does it show the true `Rs 18,450`. The file stores the amount in **paise**, not rupees.
- **What would go wrong if we trusted the guide:** every premium would look 100 times too big. The `CHECK THIS` warning (premium bigger than the sum insured) would fire on almost every claim, and any money check we build on this file would be wrong by a factor of 100.

## Mismatch 2

- **System:** CustomerHub
- **The guide says:** CustomerHub's `policy_start` is a copy of PolicyMaster's date, kept up to date by IT — "the two systems always show the same start date. You can read it from either one."
- **What I saw (and the command):** `python3 pull_claim.py C-1208` shows Policy start **2021-10-01** in CustomerHub vs **01/10/2026** in PolicyMaster — five years apart. The Finance file backs PolicyMaster: the first premium was paid on 01/10/2026.
- **What would go wrong if we trusted the guide:** a handler would think the policy is 5 years old, past the 24-month joint-replacement waiting period, and approve Sneha's Rs 3,40,000 knee-replacement claim. PolicyMaster (the trusted source for policies) says the policy started weeks before the surgery, so the claim is excluded until 01/10/2028. Meridian would wrongly pay Rs 3,40,000.

## Mismatch 3

- **System:** PolicyMaster
- **The guide says:** PolicyMaster allows 60 calls per minute for all users together.
- **What I saw (and the command):** `python3 check_limit.py` (run three times, one minute apart) — each time the first 10 calls were answered and calls 11–15 were refused with `429: TOO MANY CALLS. TRY LATER.` The real limit is about 10 calls per minute, not 60.
- **What would go wrong if we trusted the guide:** we would build our program for a 60-call budget that does not exist. On a busy Monday, 25 handlers plus the branch offices share roughly 10 calls a minute, so a batch of pulls would use up the budget in seconds and everyone would get 429 refusals — handlers blocked and the program unusable. We would also have to build in waiting and retry logic that the guide never mentions.
