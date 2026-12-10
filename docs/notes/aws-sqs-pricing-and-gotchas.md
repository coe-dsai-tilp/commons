# AWS SQS: pricing and metering gotchas

Amazon SQS is pay-as-you-go with no minimum fee and a permanent free tier of 1 million requests per month.

_Figures were taken from third-party summaries (see [Sources](#sources)) and not re-checked against the AWS price list. Confirm regional rates on the [SQS pricing page](https://aws.amazon.com/sqs/pricing/) before relying on them._

## Base pricing (after the 1M free requests a month)

| Item | Price | Notes |
|------|-------|-------|
| Standard queue | $0.40 per 1M requests | Falls to $0.30 and then $0.24 per 1M at very high volume (above 100 billion requests). |
| FIFO queue | $0.50 per 1M requests | 25% premium for strict ordering and exactly-once processing. |
| Fair queue | Standard rate + $0.10 per 1M | Surcharge applies when message group IDs are used on a Standard queue. _Not confirmed against the AWS page; check before use._ |
| Data transfer | Free into SQS and within the same region | Out to the internet or across regions is billed at standard AWS rates, from about $0.09/GB. |

## Metering rules

1. **Requests are not messages.** A message lifecycle usually takes three requests: `SendMessage`, `ReceiveMessage`, `DeleteMessage`. One million messages handled one at a time are three million requests.
2. **Payloads are billed in 64 KB chunks.** Each 64 KB chunk counts as one request. A 256 KB message counts as 4, and a maximum-size 1 MiB message as 16.
3. **Empty polls are billed.** A `ReceiveMessage` on an empty queue still counts. Long polling (wait up to 20 s for a message) greatly reduces the cost of empty polls.
4. **Batching cuts cost by up to 90%.** Send, receive or delete up to 10 messages per call (up to 1 MiB in total). A batch counts as one request when its total size is under 64 KB.

## Sample monthly cost for commons, in ₹

**Assumptions** (all estimates, to be replaced by real numbers):
- One Standard queue plus a dead-letter queue (negligible traffic). The queue carries revision builds, takedown purges, and the on-boarding identity lock.
- Messages carry only ids, under 64 KB, so each costs 1 chunk and 3 requests (send, receive, delete).
- Two workers, each long-polling (20 s), so 3 polls a minute each: 2 × 3 × 60 × 24 × 30 = 259,200 requests a month in the idle case.
- Exchange rate ₹90 per US$ (assumed, not looked up). Standard rate $0.40 per 1M, taken as the same in ap-south-1.
- The free 1M requests a month is per AWS account, so other SQS users in the account share it.

| Scenario | Messages / month | Requests (3 per message + polling) | Billable (after 1M free) | US$ | ₹ |
|----------|------------------|------------------------------------|--------------------------|-----|---|
| Small (pilot) | 2,000 | 265,200 | 0 | 0 | **0** |
| Medium | 50,000 | 409,200 | 0 | 0 | **0** |
| Large (generous) | 1,000,000 | 3,259,200 | 2,259,200 | 0.90 | **about 81** |

For contrast, if the two workers short-polled once a second instead of long-polling, idle polling alone would be 5,184,000 requests a month. The Medium scenario would then cost about US$1.73, roughly ₹156.

Takeaway: at any plausible load the queue costs from ₹0 to a few hundred rupees a month. Use long polling and batch where it is easy. Indian GST (18% on AWS India invoices, not verified) would be added on top of any non-zero amount.

## Sources

- AWS, [Amazon SQS pricing](https://aws.amazon.com/sqs/pricing/)
- Cloudvisor, [AWS MQ vs SQS](https://cloudvisor.co/aws-mq-vs-sqs/)
- CloudBurn, [Amazon SQS pricing calculator](https://cloudburn.io/tools/amazon-sqs-pricing-calculator)
- Pump, [AWS SQS pricing](https://www.pump.co/blog/aws-sqs-pricing/)
- LeanOps, [SQS pricing](https://leanopstech.com/blog/sqs-pricing/)
- Akal Cloud, [SQS pricing](https://akalcloud.ai/blog/sqs-pricing/)
