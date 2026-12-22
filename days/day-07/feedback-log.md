# Feedback log: what the handler taught us

One row for each stop, surprise or correction. Write it in the handler's own words first, then turn it into a rule.

**Handler played by:** an AI chat, using the handler card   **Version tested:** my own / version 1

| # | Claim and screen | What she did or said (her words) | The rule for the real version | Test case: open, do, must happen |
|---|---|---|---|---|
| Example | C-1210, decision | "It lets me approve without an estimate?" | While a document is missing, no one can approve | Open C-1210, go to the decision screen. There is no Approve button |
| 1 | C-1204, AI summary | "The AI completely missed a Rs 14,650 difference. It just took the Rs 1,45,000 from Meena Pillai's email and told me it matched the bill." | Compare the amount claimed with the bill's own total, never the customer's email; highlight any mismatch | Open C-1204. The screen shows Rs 1,45,000 claimed and Rs 1,30,350 on the bill side by side, with the mismatch highlighted |
| 2 | C-1204, AI summary | "It isn't clear how I even open the rest of the attached documents or correct that wrong Rs 1,45,000 bill amount before making a decision." | Every attachment opens in full, and a wrong AI-extracted amount can be corrected by the handler before the decision screen | Open C-1204. All four attachments open in full; the bill amount can be corrected to Rs 1,30,350 before going to a decision |
| 3 | C-1210, decision | "It isn't clear from the button whether that sends a message straight to the customer or lets me review the wording first. I wouldn't want an automated email going out without me seeing what it says." | "Ask customer for the missing document" shows a draft message the handler reviews; nothing is sent without her click | Open C-1210, click "Ask customer for the missing document". A draft message appears for review. Nothing is sent until the handler clicks Send |
| 4 | C-1208, AI summary | "It lists 'Missing documents: none', yet in the notes it says the bill's own text wasn't included. If this claim had been payable, I wouldn't have been able to verify that Rs 3,40,000 at all." | "Missing documents: none" must not imply the amounts are verified; when the bill text is absent, the amount on bill reads "not found / cannot verify" | Open C-1208. The amount on bill reads "not found / cannot verify", not a passing match |

**The wrong AI answer she found, and what the real version will do about it:**

C-1204: the AI took the Rs 1,45,000 from Meena Pillai's email and presented it as the amount on the bill, marked the two amounts as matching, and showed "Points for the handler: none". The bill document itself says NET PAYABLE Rs 1,30,350 — a Rs 14,650 difference. The real version will extract the total from the bill document itself, show "not found" when the bill text is absent, highlight any mismatch, and let the handler open the full documents and correct the amount before deciding.

**The one change I made (Job D), and the result of my test case:**

Change requested (her "one thing that must change first"): on screen 2, take the amount on the bill from the bill document's own total line, not from the customer's email; show "not found" when the bill total is absent; highlight any mismatch in red with the difference.

Result of my test case: passed. C-1204 now shows Rs 1,45,000 claimed against Rs 1,30,350 on the bill, with the Rs 14,650 difference highlighted. The handler confirmed: "That is definitely better — seeing Rs 1,45,000 against Rs 1,30,350 with the Rs 14,650 difference highlighted in red is what should have happened in the first place." And on trust: "I'd trust it more than I did five minutes ago, enough to try it — but I'm still checking the bill myself every time." She named what is still missing: the attachments are extracts only (correction 2), and "Go to decision" still carries Rs 1,45,000 forward instead of letting her set the payable amount to Rs 1,30,350 or hold it for the difference.
