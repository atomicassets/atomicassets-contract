#!/usr/bin/env node
// Serialize the released ABI JSON to the binary abi_def that setabi stores.
//
// The chain hashes these bytes, not the JSON file, so their sha256 is the value
// that get_raw_abi returns as abi_hash and the one a signer compares with a
// setabi action. Publishing the bytes keeps that hash independent of the tool
// that proposes the deploy.
//
// Usage: node scripts/pack-abi.js [path/to/contract.abi]
//        (default build/atomicassets.abi; writes <path>.packed)
const { isDeepStrictEqual } = require('util');
const fs = require('fs');
const { ABI, Serializer } = require('@wharfkit/antelope');

const path = process.argv[2] || 'build/atomicassets.abi';
const source = JSON.parse(fs.readFileSync(path, 'utf8'));
const packed = Buffer.from(Serializer.encode({ object: ABI.from(source) }).array);

// The serializer drops content that it does not know, and the chain does not
// validate setabi payloads, so compare the packed form with the source.
const decoded = JSON.parse(JSON.stringify(Serializer.decode({ data: packed, type: ABI })));
const isEmpty = (value) => value === undefined || (Array.isArray(value) && value.length === 0);
for (const key of new Set([...Object.keys(source), ...Object.keys(decoded)])) {
  if (key === '____comment' || (isEmpty(source[key]) && isEmpty(decoded[key]))) continue;
  if (!isDeepStrictEqual(source[key], decoded[key])) {
    console.error(`pack-abi: "${key}" differs between ${path} and its packed form`);
    process.exit(1);
  }
}

fs.writeFileSync(`${path}.packed`, packed);
console.log(`pack-abi: ${path}.packed: ${packed.length} bytes`);
