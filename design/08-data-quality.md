# Data quality

Two kinds of checks run every morning:

- **Tests** stop the build. If one fails, the marts keep the last good numbers and an email goes out.
- **Checks** are findings. They never stop the build; they are counted in `fct_data_checks` and shown on the dashboard's Trust tab.

A rule goes in as a test when bad rows would make a number wrong. It goes in as a check when the data is what the source really holds, and the business needs to see it.

## How each one came about

### Tests: the build stops

| Test | What I saw or asked | Result |
|---|---|---|
| `unique` + `not_null` on every ID | A repeated or empty ID counts an order twice or not at all | pass |
| `relationships`, child to parent (15) | A child row with no parent is money with no order behind it: a refund, a payment or an item that belongs to nothing | pass |
| `not_null` on the 9 foreign keys | An empty link passes the relationships test, then drops out of every join | pass |
| `relationships` on the 4 event links | Without them, a broken link makes the funnel wrong and nobody notices | pass |
| `delivered_at` filled when delivered, `cancelled_at` when cancelled | If an order is cancelled, it must have a cancelled time | pass |
| `accepted_values` on order and payment status | A new status nobody planned for would fall out of every mart silently | pass |
| Order times move forward | A step out of order makes kitchen or ride time negative | pass |
| Profit parts add up, to the cent | Net must equal what came in minus what went out | pass |
| Refund dated after its order | A hand-typed ID can match a real order and still be the wrong one; a refund can't come before its order | pass |

### Checks: shown on the Trust tab

| Check | What I saw or asked | Found |
|---|---|---|
| Delivered order outside every courier shift | Why are the shift rows empty for most orders? | 81.2% |
| Order never reached delivered or cancelled | Where do the 20% of orders that weren't delivered go? Only 7.1% were cancelled | 12.9% |
| Refund still pending | Approved refunds only, because pending might still be rejected | 49.2% |
| Refund order ID typed by hand | People type IDs into the sheet; staging cleans them | 33.2% |
| Bicycle faster than 25 km/h | Shows ride times can't always be trusted | 11.8% |
| Promo used below its minimum spend | People type promo codes, and the app may not enforce the minimum | 2.9% |
| GPS ping resent by the device | Repeated pings inside one file inflate distance; staging removes them | 845 rows |
| Payment differs from order total | Revenue must match what was charged | 0 |
| Items don't add up to the subtotal | Revenue must match what was ordered | 0 |
| Refund larger than the order total | A refund bigger than the order is on the wrong order | 0 |

## What shaped the thinking

| Idea | Where it shows here | Source |
|---|---|---|
| Quality is fixed where data is created, judged where it is used | Hand-typed refund IDs are cleaned in staging and shown on the Trust tab, so the sheet's owner can fix them at the source | Redman, [Data's Credibility Problem](https://hbr.org/2013/12/datas-credibility-problem), HBR 2013 |
| A record with one wrong value is unusable, not 90% right | Checks count failing rows, not failing fields | same, the Chevron case |
| Quality is more than accuracy | Trust tab (accuracy), "Marts last rebuilt" (timeliness), captions such as "late = 60 minutes" (interpretability), read-only dashboard role (access security) | Wang & Strong, [Beyond Accuracy](https://doi.org/10.1080/07421222.1996.11518099), 1996 |
| A value cleaned to a format can still be wrong | Refunds are checked against the order they claim: it must exist, the refund can't come first or be larger | O'Brien, Data Quality Under the Lens, Real World Data Science, Dec 2026 |
| A marketplace earns only when an order is completed | Placed to delivered, 80%; the 12.9% that never finished is a check | Croll & Yoskovitz, Lean Analytics, ch. 13 |

## Verified

- Each test and check was run as a query before it was added; the results above are from 23 Dec 2026.
