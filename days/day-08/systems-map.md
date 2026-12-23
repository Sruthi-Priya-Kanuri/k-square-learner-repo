# Meridian's systems map

Fill in one block for each system. Use your own words. Write only what you saw yourself, or what the IT guide says and you checked.

**The connection ladder (best first):**

1. **Official API:** the system answers programs on purpose. It is the owner's promise.
2. **Database copy:** read-only, from a copy of the database, never the live one.
3. **File drop:** the system puts a file in a folder on a schedule.
4. **Screen automation:** a robot clicks the screens like a person. Only if nothing else exists.

**Exit plan:** if this connection stops working, or the system changes, what do we do?

---

## ClaimDesk

- **What it holds:** every claim: claim id, customer id, policy number, type, amount claimed, incident date, date received and status.
- **Trusted source for:** claims and their status.
- **Owner (who says yes to access):** Claims Operations; technical contact: IT team.
- **How we connect (ladder step and how):** ladder step 1 — official web API that answers in JSON: `GET /claims` for the list, `GET /claims/{claim_id}` for one claim (we call it on port 8001).
- **How fresh is the data:** live — handlers update the status by hand in ClaimDesk as they work.
- **Does the IT guide match what you saw?** Yes. Our program pulls claims exactly as the guide documents, and the fields came back as described.
- **Exit plan:** if the API changes or stops, ask IT to update the guide and re-test our program the same day; the guide's endpoints are simple, so a changed endpoint is quick to spot with our own pulls.

## CustomerHub

- **What it holds:** customers: customer id, name, city, phone, the date they became a customer, and their policies (each policy with a copied `policy_start` date).
- **Trusted source for:** customer contact details only (name, city, phone). Not policy facts — the copied `policy_start` proved wrong (Mismatch 2).
- **Owner (who says yes to access):** Sales and Service.
- **How we connect (ladder step and how):** ladder step 1 — official web API that answers in JSON: `GET /customers/{customer_id}` (port 8002).
- **How fresh is the data:** live, but the copied policy start dates are stale — IT does not actually keep them in sync, whatever the guide says.
- **Does the IT guide match what you saw?** Mostly. The customer API works as documented, but the guide's claim that `policy_start` is always kept up to date is false: for claim C-1208 it said 2021 while PolicyMaster said 01/10/2026.
- **Exit plan:** read only contact details from CustomerHub; always take policy facts from PolicyMaster. If the API changes, update the pull program with IT's help.

## PolicyMaster

- **What it holds:** every policy: holder, product, status, start date, sum insured, members covered and waiting periods.
- **Trusted source for:** policies and what they cover: policy status, start date, sum insured, members and waiting periods. This is the date the 2-year waiting period must be measured from.
- **Owner (who says yes to access):** Underwriting; technical contact: Raghav Iyer, the only person who knows this system well.
- **How we connect (ladder step and how):** ladder step 1 — official API, but the old style: it answers in XML with dates as DD/MM/YYYY: `GET /policy?no={policy_no}` (port 8003).
- **How fresh is the data:** live.
- **Does the IT guide match what you saw?** No. The guide says 60 calls per minute for all users, but the real limit is about 10 — `check_limit.py` got refusals (429) from call 11, three runs in a row (Mismatch 3). The data itself matched the guide.
- **Exit plan:** stay well under the real ~10 calls/min budget and add waiting and retry on 429 refusals. Write nothing to PolicyMaster from new programs, as the guide says. Raghav Iyer is a single point of knowledge — worth asking Underwriting for written docs while he is available.

## Finance file (from FinPay)

- **What it holds:** the premiums received this year, one row per payment: `policy_no`, `period`, `amount`, `paid_on` and `receipt_no`.
- **Trusted source for:** money received — the premiums that back each policy.
- **Owner (who says yes to access):** Finance.
- **How we connect (ladder step and how):** ladder step 3 — file drop. FinPay has no API for other teams; every night at 2 am it puts `premiums_paid_YYYY-MM-DD.csv` in a shared folder, and our program reads the newest file.
- **How fresh is the data:** nightly. The file is complete only for the day before — a payment made today appears in tomorrow's file.
- **Does the IT guide match what you saw?** No. The guide says `amount` is in rupees (for example 14800), but the file stores paise — MM-POL-23310 showed 1845000, and only dividing by 100 gave the true Rs 18,450 (Mismatch 1).
- **Exit plan:** keep the paise-to-rupees conversion in one place in our code so a format change is a one-line fix. If the file stops arriving or changes shape, ask Finance for a test copy and a named contact — there is no API to fall back on.

---

## The decision: one trusted source for each piece of data

| Piece of data | Trusted source | Why |
|---|---|---|
| Claim status | ClaimDesk | handlers update the status there by hand, and our program reads it directly from the API. |
| Customer's phone | CustomerHub | the guide names CustomerHub trusted for contact details, and the API returned the phone as described. |
| Policy start date | PolicyMaster | it is the policy system of record. The CustomerHub copy proved five years wrong for C-1208, and the Finance file's first premium backs PolicyMaster's date. |
| Premium paid | Finance file | FinPay's nightly file is the only place we can read money received, and each payment carries FinPay's own receipt number. |
