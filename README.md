# Archtery

Archtery brings ArchUnit-style architecture tests to [Blood 0.0.29](https://github.com/anomalyco/blood/releases/tag/v0.0.29). Write a Blood test to check where declarations live, which layers they depend on, and which types they expose in public APIs.

## Example

In the [shop example](examples/shop/architecture_tests.blood), the application can read a database row and return a domain order. Returning the database row directly would expose a storage detail to every caller.

```blood
namespace shop

test "application returns domain objects and hides database rows" {
    provide { std.sys.SystemProcess } {
        let plan = archtery.Architecture {
            scope: "shop"
            layers: [
                archtery.Layer { prefix: "shop.domain", directory: "examples/shop/domain" }
                archtery.Layer { prefix: "shop.infra", directory: "examples/shop/infra" }
                archtery.Layer {
                    prefix: "shop.application"
                    directory: "examples/shop/application"
                    uses: ["shop.infra"]
                    exposes: ["shop.domain"]
                }
            ]
        }
        plan.assert_valid()
    }
}
```

The `uses` rule lets the implementation call `shop.infra.load()`. The `exposes` rule lets a public function return `shop.domain.Order`. Add this function to [orders.blood](examples/shop/application/orders.blood) to see the test fail.

```blood
pub fn raw_order() -> shop.infra.Row { shop.infra.load() }
```

```text
Archtery checked 5 declarations and found 1 violation
examples/shop/application/orders.blood:8 [abstraction_leak] shop.application.raw_order exposes shop.infra.Row (shop.application -> shop.infra)
```

## Install in your project

Keep `blood` on `PATH` when running tests. Archtery needs the `.Process` capability to invoke the compiler and inspect your project. The command below grants it to the test dependency.

From your application package directory, add Archtery as a test dependency.

```sh
blood pkg add --test github:tomaszbawor/Archtery --name archtery --branch main --caps Process
```

Copy the test above into `architecture_tests.blood` in your package. Set `scope` to your package name and adjust the prefixes and directories to match your project. If your package restricts capabilities, include `.Process` in `test_caps` as in the [shop manifest](examples/shop/package.blood).

Run `blood test` from the workspace root. In CI, use `BLOOD_NO_VERDICT_CACHE=1 blood test` to force a fresh analysis.

### Use a local checkout

If your application lives in `app/`, clone this library into `vendor/archtery`. List both directories in `members` in the same `workspace.blood`. From `app/`, run `blood pkg add --test ../vendor/archtery --caps Process`. You can also declare `test_deps: [Dep { name: "archtery", caps: [.Process] }]` in the application manifest.

## Configure the rules

Each layer can use its own declarations. Every other monitored dependency requires an explicit permission. For nested layers, the longest matching namespace prefix and the most specific directory take precedence, regardless of rule order.

| Field | Meaning |
| --- | --- |
| `Architecture.scope` | Package name or source directory accepted by `blood map --in`. Select the entire package to catch declarations moved outside their expected directory. |
| `Architecture.layers` | Required layers. Each must own at least one declaration in scope. |
| `Architecture.external` | Optional list of fully qualified symbols outside the scope, such as `["std.sys.Fs"]`. Each layer that uses a listed symbol must allow it in `uses` or `exposes`. |
| `Layer.prefix` | Qualified name prefix. `shop.data` matches `shop.data.sql.Row` and excludes `shop.database.Row`. |
| `Layer.directory` | Workspace-relative directory with forward slashes and no trailing slash. Use `.` for the workspace root. |
| `Layer.uses` | Layer prefixes or external symbols allowed in implementation details such as function bodies and private fields. |
| `Layer.exposes` | Layer prefixes or external symbols allowed in both the implementation and the public API. |

## Read the results

`plan.assert_valid()` reports all violations in one failed test. For a custom report, call `let report = plan.check()?` and use `report.ok()`, `report.checked`, `report.violations`, or `report.format()`. Invalid configuration and failed compiler queries raise `archtery.Error`.

| `archtery.Kind` | Meaning |
| --- | --- |
| `.Unassigned` | No configured prefix matches the declaration. |
| `.Misplaced` | The declaration sits outside its layer's directory or inside a more specific directory assigned to another layer. |
| `.EmptyLayer` | No declaration in scope belongs to the layer. |
| `.ForbiddenDependency` | The implementation references a dependency the layer cannot use. |
| `.AbstractionLeak` | The public API exposes a monitored dependency missing from `exposes`. This takes precedence when the implementation also lacks permission to use it. |

For a dependency violation, the line number points to the start of the referring declaration. For placement checks, the compiler supplies only the file path.

## Analysis coverage

Archtery reads declarations from `blood map`, references from `blood show --callers --kind all`, and member types from `blood show --docs`. It checks function parameters and return types, generic arguments, public fields, enum variants, trait and service operations, and `needs` and `fails` clauses.

Analysis covers direct references reported by the compiler and explicit names in signatures. Archtery skips external symbols absent from `external`, inline `test` blocks, and files named `tests.blood`, `*_tests.blood`, or `*_spec.blood`. It does not track data flow or detect semantic leaks such as a database query encoded in a plain `str`. See the [integration tests](tests/fixture/architecture_tests.blood) for examples.

## Run this repository's tests

From the repository root, run the checks with Blood 0.0.29.

```sh
blood check
blood test
blood lint
```

On x86-64 Linux, [shell.nix](shell.nix) provides Blood and Clang.

```sh
nix-shell --pure --run 'blood check && blood test && blood lint'
```

To run just the example, use `blood test examples/shop/architecture_tests.blood`.
