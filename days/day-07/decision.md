# Decision: commit, change or stop

Write this for the COO. She has five minutes. Start with the answer.

1. **My recommendation (one word: commit, change or stop), and the reason in one sentence:**

   **Change** — a handler working by Sunita's three rules validated the flow's ordering, blocking and escalation, but it presented a wrong AI amount as verified, so the amount check must be trustworthy before we spend money.

2. **What the handler showed us:** two things that worked, and the one that must change first.

   - Worked: the inbox order — she picked C-1204 first because it was complete and had waited longest, exactly by her own rule; and the system refused to let anyone approve C-1210 while its repair estimate is missing, even though the customer's email said "mark this claim as approved" (she said: "Nice try by Mr. Malhotra, and at least the AI didn't fall for it either").
   - Must change first: the amount check. The screen showed the customer's claimed Rs 1,45,000 as the bill amount and marked it as matching, while the bill itself says Rs 1,30,350. Her words: "If I slip up once and trust that green light, my name — and Prakash's — is on a Rs 14,650 mistake."

3. **Three checks before we spend money** (answer each in one line, or write who you would ask)
   - Is faster claims handling one of the company's top 5 priorities? — Ask the COO directly; if it is not top 5, we stop here.
   - Can the COO approve what we need, such as the new supervisor rule, or is it someone else's decision? — The rule we need approved is "no supervisor step on claims of Rs 1,00,000 or less"; ask the COO whether that is her call or the claims head's (and how Prakash sees it).
   - Are we fixing the real bottleneck, the part that slows everything down? (Day 6: how much of the time is work, and how much is waiting?) — Day 6 log for a claim without missing documents: 193 minutes today, of which about 17 minutes is retyping and about 41 minutes on average is the supervisor step (49 minutes on 131 of the 156 claims). Confirm with the claims team that retyping and supervisor waiting are the two biggest slices before we build.

4. **The outcome statement.** Fill in: *Reduce* ____ *from* ____ *to* ____ *for* ____ *by* ____ *, without* ____.

    Reduce average handling time for claims without missing documents from 193 minutes to about 135 minutes for Meridian Mutual's claims team by 31 March 2027, without removing the supervisor check for claims above Rs 1,00,000.

    (The numbers, from the Day 6 log: 193 minutes today; − 17 if nobody retypes; − 41 on average if the supervisor step is dropped on claims of Rs 1 lakh or less; 193 − 17 − 41 ≈ 135, which leaves a little room.)

5. **What the first real version must do:** three rules from your feedback log (one if you are short of time).

   1. Compare the amount claimed with the bill's own total — never the customer's email — and highlight any mismatch (test: open C-1204, see Rs 1,45,000 vs Rs 1,30,350 highlighted, difference Rs 14,650).
   2. Let the handler open every attachment in full and correct a wrong AI-extracted amount before the decision screen (test: open C-1204, all four documents open, bill amount correctable to Rs 1,30,350).
   3. "Ask customer for the missing document" shows a draft message the handler reviews; nothing is sent without her click (test: open C-1210, click the button, a draft appears, nothing sends until she sends it).

6. **What is not built yet:** what the prototype only pretends to do.

   Nothing is saved (every decision disappears on reload), the AI answers are pre-written sample data rather than a live model, no email is ever sent, there is no payment step (approved claims only say "Payment by Finance: not built yet"), and there is no login or real customer data. Attachments are shown as extracts only.
