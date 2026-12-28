build:
	mkdir -p build
	cdt-cpp -abigen -contract=atomicassets -I./include src/atomicassets.cpp -o build/atomicassets.wasm
	$(MAKE) build-test-consumer

# Test-only fixture: a minimal EXTERNAL contract that reads atomicassets tables
# through include/atomicassets-interface.hpp. Catches header regressions the
# main suite cannot see (atomicassets itself never includes that header), e.g.
# the get_self()-vs-ATOMICASSETS_ACCOUNT anchoring bug fixed in PR #21. Consumed
# by the interface-header VeRT tests; NOT a release artifact.
build-test-consumer:
	mkdir -p build
	cdt-cpp -abigen -contract=ifaceconsumr -I./include tests/fixtures/interface-consumer/interface-consumer.cpp -o build/interface-consumer.wasm

# Release-only ABI normalization. CDT 4.1 changed two -abigen spellings
# (pair fields first/second; vector<uint8_t> as `bytes`) that break existing
# integrations. The VeRT test suite is written against the raw CDT 4.1 abi, so we
# patch ONLY for distribution/on-chain deploy, never for the test build. The wasm
# is identical either way (abi labels don't affect the binary wire format).
patch-abi:
	python3 scripts/patch-abi.py build/atomicassets.abi

# Write the binary ABI that setabi stores, so a release publishes the hash the
# chain reports. Needs the node dependencies (yarn install).
pack-abi:
	node scripts/pack-abi.js build/atomicassets.abi

# Build the distributable artifacts (wasm + legacy-compatible abi) for release /
# `cleos set contract`. Do NOT use for running tests, use `make build`.
# Sequence build -> patch-abi via sub-makes so `make -j release` cannot start
# patch-abi before build has produced build/atomicassets.abi.
release:
	$(MAKE) build
	$(MAKE) patch-abi
	$(MAKE) pack-abi

export-memory:
	wasm2wat build/atomicassets.wasm | sed -e 's|(memory |(memory (export "memory") |' > atomicassets.wat
	wat2wasm -o build/atomicassets.wasm atomicassets.wat
	rm atomicassets.wat

.PHONY: build build-test-consumer patch-abi pack-abi release export-memory clean
clean:
	-rm -rf build