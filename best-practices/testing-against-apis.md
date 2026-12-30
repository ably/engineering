# Testing against APIs

A mock shows that your code does what you expected. It can't show that the API does.

1. **If your code depends on something an API decides, test that against the real API.** You only need this where a mock would leave real doubt. A sandbox or test mode counts. Validating requests against the API's schema doesn't. Mock the rest, using real responses or the specification, not memory.
2. **If you maintain a client library for an API, test the library that way.** Code that uses the library can then mock it, except where statement 1 applies.
3. **Make sure a failure reaches someone who will act on it.** A retry must not hide it.
4. **Find out why it failed before you change the test, mock or recording.**
5. **If you provide the API, callers depend on how it behaves, not only on its schema.** Treat a change to a default, an order or an empty value as one they may notice.

Each project decides how many of these tests to have, when they run, and whether they block a release.

## Examples

| Example | Test against the real API? | Why |
| --- | --- | --- |
| An SDK publishes a message, or resumes a connection | Yes, against the sandbox | The server decides whether it worked |
| An SDK parses its options | No | A unit test settles it |
| Chat, Spaces or AI Transport uses our Pub/Sub SDK | Only for what the platform decides, such as presence or history | The Pub/Sub SDK has its own tests |
| Our website has its own client for an internal API | Yes for the client. The rest of the website can mock it | Nothing else shows that the client still matches the API |
| The CLI or the Terraform provider calls our Control API | Yes, including on data that older versions created. Recordings are fine on pull requests | The API decides what it accepts and returns |
| We change the Control API | Yes. Our own callers' tests, such as the CLI's, are a good check | Customers, the CLI and the Terraform provider all depend on it |
| Our website calls Stripe | When we change the code that calls Stripe, or the Stripe version, in test mode. Recordings are fine otherwise | Stripe maintains the API and the library, and versions both |

## Sources

If one of these changes, or you disagree with a statement, propose a change to this page.

- **Statement 1:** our [SDK integration testing policy](https://github.com/ably/specification/blob/main/uts/docs/integration-testing.md), [AI Transport test guide](https://github.com/ably/ably-ai-transport-js/blob/main/test/integration/AGENTS.md) and [CLI decision on recordings](https://github.com/ably/ably-cli/blob/main/docs/decisions/0001-record-and-replay-control-api-e2e.md); [Software Engineering at Google, chapter 13](https://abseil.io/resources/swe-book/html/ch13.html)
- **Statement 2:** Google's [Don't Mock Types You Don't Own](https://testing.googleblog.com/2020/07/testing-on-toilet-dont-mock-types-you.html)
- **Statement 3:** [Martin Fowler on contract tests](https://martinfowler.com/bliki/ContractTest.html)
- **Statement 4:** [Software Engineering at Google, chapter 12](https://abseil.io/resources/swe-book/html/ch12.html)
- **Statement 5:** [Hyrum's Law](https://www.hyrumslaw.com/)

The [pull request that added this page](https://github.com/ably/engineering/pull/66) has the history.
