# Day 8 field report: Meridian's systems

Written for the COO of Meridian Mutual. She knows claims very well; she does not know the IT systems in detail. Every fact below comes from a command we ran today or from Farhan's IT guide.

## 1. Summary for the COO (4 to 6 lines)

Before we build the real thing, we checked Meridian's four systems against the IT guide Farhan wrote in 2022. Our claim-pull program now reads all four systems in seconds and ends with a policy check that says OK or STOP. The guide is right about where the data lives, but it no longer matches the systems in three places: the finance file stores amounts in paise, not rupees; CustomerHub's copied policy start date is out of date; and PolicyMaster allows about 10 calls a minute, not 60. None of these break the build, but each one would have cost real money or blocked handlers if we had trusted the guide. The one thing to know before we build: we now know exactly which system to trust for each fact, and we have asked Farhan for the small things we still need.

## 2. The four systems, in one line each

- **ClaimDesk:** every claim and its status, on a live JSON API (port 8001) — our trusted source for claims. An API is a way for programs to ask a system questions and get answers.
- **CustomerHub:** customer names, cities and phones, on a live JSON API (port 8002) — trusted for contact details only, because its copied policy start date proved wrong.
- **PolicyMaster:** the policy system since 2009 — status, start date, sum insured, members covered and waiting periods, answered in XML (an older format) on port 8003 — trusted for policies, but limited to about 10 calls a minute.
- **Finance file (from FinPay):** a nightly CSV drop of the year's premium payments — trusted for money received, but the amount column is in paise, not rupees.

## 3. The three mismatches, and why they matter for claims

1. **The finance amount.** The guide says the `amount` column is in rupees, but `grep MM-POL-23310 finance-drop/premiums_paid_2026-12-22.csv` shows 1845000 — and the program prints the true figure, Rs 18,450, only after dividing by 100. The file stores paise (the smallest coin unit), not rupees. If we had trusted the guide, every premium would look 100 times too big, our "premium bigger than the sum insured" check would fire on almost every claim, and any money check built on the file would be wrong by a factor of 100.
2. **The policy start date in CustomerHub.** The guide says the copy in CustomerHub is kept in sync with PolicyMaster, but for claim C-1208 the two systems disagree: CustomerHub says 2021-10-01, PolicyMaster says 01/10/2026 — five years apart. The finance file backs PolicyMaster: the first premium for that policy was paid on 01/10/2026. If a handler trusted the copy, she could approve claims that the waiting periods exclude.
3. **The PolicyMaster call limit.** The guide says PolicyMaster allows 60 calls per minute for all users together. We ran `python3 check_limit.py` three times, a minute apart: each time the first 10 calls were answered and calls 11–15 were refused with `429: TOO MANY CALLS`. The real limit is about 10 calls a minute. If we had trusted the guide, our program would have been designed for a budget that does not exist — on a busy Monday, 25 handlers plus the branch offices would exhaust it in seconds and everyone would get refusals.

## 4. Trusted sources

We trust **PolicyMaster** for the policy start date: the guide names it the trusted source for policies and what they cover, and the evidence agrees — CustomerHub's copy was five years wrong, and the first premium in the finance file backs PolicyMaster's date. For claim C-1208 (Sneha's knee replacement, Rs 3,40,000): her policy has a 2-year waiting period for joint replacement. A handler trusting CustomerHub would have seen a 5-year-old policy, concluded the waiting period had passed, and approved the claim. PolicyMaster shows the policy was only 7 weeks old at the surgery, so the claim is excluded until 01/10/2028 — Meridian would have wrongly paid Rs 3,40,000.

## 5. What we still need from IT

- Read-only access to the four systems for the build, with a clear end date.
- A test copy of the finance file, and one answer per mismatch: is the amount now stored in paise? has the CustomerHub `policy_start` copy stopped syncing? what is PolicyMaster's real call limit?
- Written documentation for PolicyMaster while Raghav Iyer — the only person who knows it well — is available.

Farhan has our full findings in a separate message, with a one-minute check for each mismatch.
