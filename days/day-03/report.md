# Day 3 field report: ClaimDesk's server, built from code

_A field report for Ramesh Iyer's team at Meridian Mutual. You know your business and your systems; you did not watch me work. Every number below came out of my own terminal today._

## 1. Summary for Ramesh

Could you rebuild it exactly? Yes — today I deleted the entire setup (web server, security group, storage bucket) and rebuilt all of it from the code in the repository. Terraform itself took **1m29s**; the application finished installing itself a few minutes later and answered `HTTP 200` on its health page. Who can open it? Only addresses approved in the code can reach the web page — the rule is one file line, and anything changed by hand is detected and undone. I know both things because I tested them myself: I opened the access rule to the whole internet by hand, watched Terraform catch it as drift, and closed it again with one `terraform apply`.

## 2. What I did

### Job A: a home for claim documents

- **My "Plan: ..." line:** `Plan: 1 to add, 0 to change, 0 to destroy`
- **Why it matters to Meridian:** customers' claim photos now go to a private S3 bucket (name starts with `claimdesk-documents-`) that is described in code. The bucket is private by default, it survives the web server being replaced, and it is not on the server's own disk — so a lost server never means lost claim documents.

### Job B: somebody left the door open

- **What `terraform plan` showed me (one or two lines):** the security group had an extra hand-made rule allowing `0.0.0.0/0` (the whole internet) on port 80. Terraform caught it: `~` on the door, a `-` in front of `0.0.0.0/0`, and `Plan: 0 to add, 1 to change, 0 to destroy`. After apply, `terraform plan` said "No changes."
- **What I would ask before closing the door at a real client:** who opened it and why — a planned demo, a vendor test, or a mistake? Does anything in flight depend on it right now? I would still close it at once if customer data was exposed (it was here), but knowing the "why" stops the same door being reopened next Saturday.

### Job C: the handover test

- **How long the rebuild took:** `real 1m29.090s` for Terraform to plan and build all three resources; the app then installs itself on the new server in about five minutes.
- **What came back, and what did not:** the server, the security group, the bucket, and a working application (`HTTP 200` on `/docs`) all came back from nothing but the files in the repo. The claims data did **not** come back: `GET /claims` returned `[]`. Code rebuilds infrastructure, but it is not a backup of data — data needs its own backup and restore plan.

## 3. One risk I see

Two things worry me in this setup. First, the database runs on the web server itself: Job D showed that one line in the settings file (`app_env = "demo"`) makes Terraform plan to **replace** the server (`-/+`, "1 to add, 0 to change, 1 to destroy") — every claim would be destroyed by a one-word change. Second, the access rule is a single hard-coded internet address: mine changed during the day (different networks, rotating mobile addresses), and each time the team would be locked out until someone edits a file. The first thing I would check is how the database is backed up, and whether that address belongs to a stable connection or a dynamic one.

## 4. How I used AI

- **The most useful question I asked, and what I learned:** why does Terraform plan to *replace* the server instead of just editing it when `app_env` changes? Because the setting is passed through `user_data`, which runs only on a machine's first boot — so the only way Terraform can apply it is to build a new machine.
- **One thing the AI told me that I checked in my own terminal, and what I found:** I asked what a "dangerous plan" looks like, and it said to look for `-/+` with "must be replaced". I checked in Job D: `terraform plan` showed exactly `-/+ destroy and then create replacement` for the server, confirming it.

## 5. One problem I hit

My control machine, my phone, and the lab network all had different internet addresses, and the door allows exactly one at a time. The phone's mobile address kept rotating between attempts, and the office network's web filter blocked plain-HTTP IP pages outright, so browser checks kept failing with "site can't be reached" even though the app was healthy. I fixed it by fetching the control machine's own address with `curl https://checkip.amazonaws.com`, putting that one (stable) address in the door, and verifying with `curl`: `HTTP 200` on `/docs` and `[]` on `/claims`. The lesson for Meridian: a single-IP door is fragile in real networks — the rule needs an owner and a change process, just like everything else in the code.
