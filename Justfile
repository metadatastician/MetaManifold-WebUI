# SPDX-License-Identifier: MPL-2.0
# Task runner (estate standard: just, never Make).
# install.sh / install.jl remain the canonical installers; these recipes are
# thin wrappers for local development.

# Run the Julia test suite
test:
    julia --project=. -e 'using Pkg; Pkg.test()'

# Instantiate the Julia environment
instantiate:
    julia --project=. -e 'using Pkg; Pkg.instantiate()'

# Syntax-check all Julia sources
check-syntax:
    julia scripts/check-julia-syntax.jl

# Run the shell self-tests
test-scripts:
    bash scripts/tests/test-classify-change.sh
    bash scripts/tests/test-no-new-python.sh

# Validate the repo deed and K9 contracts (standards tools)
validate-contracts:
    bun ../standards/1-formats/deed/tools/deed_lint.js MetaManifold-WebUI_chora.deed
    ../standards/1-formats/k9/tools/k9-validate.sh --strict coordination.k9 ci-config.k9.ncl
