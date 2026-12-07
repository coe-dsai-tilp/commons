# Competitor survey: MOOC platforms

As of 2026-12-04. Based on web search results, not hands-on testing. Items
marked † come from background knowledge and were not checked. Ratings and
recommendations are judgement calls.

## Summary / takeaways

- **Open edX** is by far the winner, but also very expensive in resources and in
  administration requirements.
- **Moodle** looks promising, but self-enrolment is virtually absent. It is also
  PHP with server-side rendering, which is in itself a bottleneck.
- **SWAYAM Central** is a future possibility. It might carry compliance
  requirements that affect architectural decisions here and now.

## Verdict on Frappe

Based on [competitor-frappe.md](competitor-frappe.md), it would appear that,
with a small contributor strength, security lapses abound in an ambitious
"framework". It is worth considering rolling out a quick-and-dirty solution of
our own.

## 1. Who else competes?

| Platform                | Kind                      | Recent signal                                                                                       |
|-------------------------|---------------------------|------------------------------------------------------------------------------------------------------|
| Coursera + Udemy        | Commercial, merged        | [Acquisition](https://www.highereddive.com/news/coursera-to-acquire-udemy-to-create-25b-mooc-giant/808212/), reported [closed May 2026](https://letsdatascience.com/news/coursera-and-udemy-complete-25b-merger-creating-skills-platf-f913e24a) |
| edX (2U)                | University courses        | [edX app in ChatGPT](https://2u.com/newsroom/2u-launches-edx-app-chatgpt-help-learners-discover-world-class-university-programs/) |
| FutureLearn             | University courses        | [AI translation](https://www.futurelearn.com/info/press/futurelearn-releases-100s-of-courses-in-italian), [York partnership](https://www.york.ac.uk/news-and-events/news/2026/quality/york-futurelearn-online-learning/) |
| SWAYAM / NPTEL          | Indian public, for credit | [UGC letter on July 2026 courses](https://www.ugc.gov.in/pdfnews/2912065_Letter-SWAYAM-MOOCs-July-Semester-2026.pdf) |
| FUN MOOC                | French public             | [Offers Moodle alongside Open edX](https://www.france-universite-numerique.fr/) |
| XuetangX                | Chinese, Tsinghua-linked  | Little recent news found                                                                             |
| LinkedIn Learning, Udacity† | Professional skills   | Not researched in depth                                                                              |

[Class Central](https://www.classcentral.com/report/mooc-platforms/) keeps a
longer list.

## 2. Open source options

| Option                                      | License       | Fit for MOOCs                                  |
|---------------------------------------------|---------------|------------------------------------------------|
| [Open edX](https://docs.openedx.org/en/latest/community/release_notes/verawood/feature_release_notes.html) | AGPL v3 | Built for MOOCs; heaviest to run |
| Moodle                                      | GPL v3+       | General LMS; very widely used                  |
| Canvas LMS                                  | AGPL v3†      | Institutional LMS rather than public MOOC†     |
| [Frappe Learning](https://github.com/frappe/lms) | LMS AGPL v3; framework MIT | Lightweight     |

## 3. Gen-AI and API friendliness

| Option          | APIs                      | Built-in AI                                      | MCP (agent access)                        |
|-----------------|---------------------------|--------------------------------------------------|-------------------------------------------|
| Open edX        | REST†                     | [AI Extensions](https://github.com/openedx/openedx-ai-extensions), multi-provider via LiteLLM | [Third-party plugin](https://github.com/blend-ed/openedx-mcp), staff operations |
| Moodle          | Web Services              | [AI subsystem](https://moodledev.io/docs/4.5/apis/plugintypes/ai) in core since 4.5; [providers include Claude and Ollama](https://ai.pimenko.com/ai-in-moodle/) | [Third-party](https://marketplace.moodle.com/plugins/webservice_elediamcp) |
| Canvas          | REST, GraphQL, LTI 1.3    | Not researched                                   | [Community servers](https://github.com/NelsonSpencer/canvas-mcp) |
| Frappe Learning | REST, webhooks            | [Frappe Flow agent](https://frappe.io/learning)  | [Community server](https://glama.ai/mcp/servers/anggun-indra/frape-lms-mcp-tools) |

No official MCP server from any of the four projects was confirmed.

## 4. Shortcomings

| Option          | Shortcomings                                                                                          |
|-----------------|-------------------------------------------------------------------------------------------------------|
| Open edX        | Complex to operate. A single server [has no high availability](https://docs.tutor.edly.io/tutorials/scale.html); multiple application nodes are documented only for Kubernetes. AI Extensions is still described as experimental or proof of concept. |
| Moodle          | Course and cohort model is not designed around open public enrolment†. Scale limits not researched.    |
| Canvas          | [Breach and outage in 2026](https://en.wikipedia.org/wiki/2026_Canvas_data_breach) on Instructure's hosted service. Self-hosted limits not researched. |
| Frappe Learning | SCORM is supported, with a sandboxed player, but compliance depth (1.2 or 2004, sequencing) is unverified. Many security advisories, including critical SCORM path-traversal ones; see [competitor-frappe.md](competitor-frappe.md). No independent scale benchmarks found.   |
| Commercial      | Closed platforms: limited control over data, branding, pricing and AI features†.                       |

## Recommendation

- **Open edX** if the goal is a real MOOC: large public cohorts, authoring and
  certificates.
- **Frappe Learning** if the goal is a small pilot with little operational work.
- **Moodle** if the users are enrolled students of an institution.

## Impact on our architecture

To verify before choosing Open edX (all †):

- It is usually deployed with Tutor, which runs containers and ships Caddy as
  its proxy.
- It needs more than one data store (MySQL and MongoDB, plus Redis), so
  "DB server" is more than one service.
- AGPL requires offering source to network users of a modified version.

## Open questions

- Who are the learners, and in which country?
- Expected enrolment and peak concurrent users?
- Are credits or certificates required (for example SWAYAM credit transfer)?
- Is AI meant for learners, authors, administrators or all three?
