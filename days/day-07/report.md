# Day 7 field report: would a handler use it?

For the COO of Meridian Mutual and her claims team. You know claims very well; you did not see our test. Plain words first, and every number comes from our Day 6 queries or today's worksheets.

## 1. Summary for the COO (4 to 6 lines)

Change, not commit yet. We tested the claims-flow prototype with a handler played by an AI set up with Sunita's rules: oldest complete claim first, every amount must match the bill, nobody approves while a paper is missing — and above Rs 1 lakh the supervisor signs too. The flow got the order, the blocking and the escalation right, but it showed a wrong amount as verified: it said a Rs 1,45,000 claim matched the hospital bill when the bill's own total is Rs 1,30,350. The handler said she would not use it on Monday until that check is trustworthy, because the mistake would carry her name. We fixed the warning in the prototype; the next step is a small test with two of your real handlers.

## 2. What we showed

Screen 1, claims inbox: complete claims first, longest wait on top, claims with missing documents in their own group with the missing document named. Screen 2, AI summary: the AI's one-line draft labelled "AI draft: please check", the amount claimed and the amount on the bill side by side, the customer's documents next to them. Screen 3, decision: only the buttons the claim's status allows — above Rs 1,00,000 the approve button becomes "Approve and send to supervisor", never straight to Approved. Screenshots of all three screens are attached in this folder.

## 3. What the handler corrected

| What she said | The rule for the real version | Test case |
|---|---|---|
| "The AI completely missed a Rs 14,650 difference. It just took the Rs 1,45,000 from Meena Pillai's email and told me it matched the bill." | Compare the amount claimed with the bill's own total, never the customer's email; highlight any mismatch | Open C-1204: Rs 1,45,000 claimed and Rs 1,30,350 on the bill shown side by side, mismatch highlighted |
| "It isn't clear how I even open the rest of the attached documents or correct that wrong Rs 1,45,000 bill amount before making a decision." | Every attachment opens in full, and a wrong AI-extracted amount can be corrected before the decision screen | Open C-1204: all four attachments open in full; the bill amount can be corrected to Rs 1,30,350 |
| "It isn't clear from the button whether that sends a message straight to the customer or lets me review the wording first." | "Ask customer for the missing document" shows a draft the handler reviews; nothing sends without her | Open C-1210, click the button: a draft appears; nothing is sent until she clicks Send |
| "It lists 'Missing documents: none', yet in the notes it says the bill's own text wasn't included." | "None" must not imply amounts are verified; when the bill text is absent, show "not found / cannot verify" | Open C-1208: amount on bill reads "not found", not a passing match |

## 4. One wrong AI answer

C-1204 (Meena Pillai, emergency appendix surgery). The AI's summary said the amount on the bill was Rs 1,45,000, marked it as matching the claim, and wrote "points for the handler: none". The final bill shown right next to it adds up to Rs 1,30,350 (surgery 98,000 + room 16,000 + medicines 7,450 + investigations 8,900) — the AI had copied the figure from the customer's email instead of reading the bill. Our handler added the lines herself and stopped: "If I hadn't checked the bill myself, I would have been putting my name — and Prakash's — on an overpayment." The real version will read the total from the bill document itself, show "not found" when there is no bill text, highlight any mismatch in red, and let the handler correct the amount before deciding.

## 5. The outcome statement

Reduce average handling time for claims without missing documents from 193 minutes to about 135 minutes for Meridian Mutual's claims team by 31 March 2027, without removing the supervisor check for claims above Rs 1,00,000. (From the Day 6 log: 193 minutes today; about 17 minutes of retyping removed; about 41 minutes on average removed by dropping the supervisor step on claims of Rs 1 lakh or less; 193 − 17 − 41 ≈ 135, which leaves a little room.)

## 6. How I used the AI coding tool

- One thing it got wrong or left out, and how I found it: the first build showed the amount on the bill as Rs 1,45,000 and marked it as matching — it had copied the customer's email figure instead of reading the bill's own total (Rs 1,30,350). I found it when the AI handler refused to trust the summary, added up the bill lines herself and asked why nothing was highlighted. The same build also wrote "Missing documents: none" on C-1208 while the bill text was not in the documents at all — the AI handler caught that too.
- The change request that worked best, word for word: "On screen 2 (AI summary), for every claim: take the amount on the bill from the bill document's own total line, not from the customer's email or the ai_answer field. If the bill total is not in the documents, show 'not found'. If the bill total differs from the amount claimed, highlight both amounts in red with the difference. Example: C-1204 must show claimed Rs 1,45,000 vs bill Rs 1,30,350, difference Rs 14,650, highlighted. Do not change anything else."
