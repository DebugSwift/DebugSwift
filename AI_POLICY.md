# AI Policy

DebugSwift runs directly inside host iOS apps and hooks into sensitive runtime internals (networking, memory, storage, and UI). Shipping new features without disciplined engineering makes this codebase unsafe and difficult to maintain.

- **Declare AI usage in your PR.** State which AI tools were used and what parts they touched so reviewers can inspect generated code more carefully.
- **Rely on engineering intuition first.** Validate ideas with your own judgment and feedback from maintainers or fellow developers before trusting AI output.
- **Check security and side effects.** Verify every change locally for runtime safety, memory/performance impact, sensitive data handling, and regressions before opening a PR.
- **Take full ownership of your diff.** Every submitted line is your responsibility—you must understand how it works and be ready to refine or fix it during review.
- **Maintainability beats feature count.** Contributions that add features at the expense of code quality, security, or side-effect safety will be rejected.
