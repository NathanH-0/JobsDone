# Changelog

## [1.8.0](https://github.com/petzkod5/JobsDone/compare/v1.7.0...v1.8.0) (2026-12-10)


### Features

* add an Old School RuneScape sound pack ([#36](https://github.com/petzkod5/JobsDone/issues/36)) ([e26d8e0](https://github.com/petzkod5/JobsDone/commit/e26d8e02ac967bc6a01b98824620e2222514e008))
* add Stronghold Crusader notification sound pack ([#35](https://github.com/petzkod5/JobsDone/issues/35)) ([93dffa5](https://github.com/petzkod5/JobsDone/commit/93dffa5917120387cae8df6df184cab0a6fcb084))
* notify authors about merge readiness, CI failures, and requested changes ([#34](https://github.com/petzkod5/JobsDone/issues/34)) ([4d959ee](https://github.com/petzkod5/JobsDone/commit/4d959ee1c6fdefed4c23626f3b69125dcc464972))


### Bug Fixes

* **release:** avoid deprecated Homebrew macOS comparison ([#32](https://github.com/petzkod5/JobsDone/issues/32)) ([c9b47d9](https://github.com/petzkod5/JobsDone/commit/c9b47d9039cf35ffe36651cf054ce47d531c869a))

## [1.7.0](https://github.com/petzkod5/JobsDone/compare/v1.6.0...v1.7.0) (2026-11-13)


### Features

* **menu:** replace per-type history lists with a compact Recent Activity feed ([#30](https://github.com/petzkod5/JobsDone/issues/30)) ([7956440](https://github.com/petzkod5/JobsDone/commit/7956440bcb42f1c36587c2a4d777a1a9466ff243))
* notify when others comment on your PRs ([#28](https://github.com/petzkod5/JobsDone/issues/28)) ([8554cfb](https://github.com/petzkod5/JobsDone/commit/8554cfb2b37961181036946769fd34d1acc82d1d))
* **settings:** redesign the settings window as a grouped form ([#31](https://github.com/petzkod5/JobsDone/issues/31)) ([2157291](https://github.com/petzkod5/JobsDone/commit/21572913fb0923ea0c420bcca1e366bb6fcef948))

## [1.6.0](https://github.com/petzkod5/JobsDone/compare/v1.5.0...v1.6.0) (2026-11-07)


### Features

* add registered sound packs and settings selection ([#21](https://github.com/petzkod5/JobsDone/issues/21)) ([348e77e](https://github.com/petzkod5/JobsDone/commit/348e77e7835d818844b114c3f28a77fcca3236a2))
* alert when issues open in owned repositories ([#22](https://github.com/petzkod5/JobsDone/issues/22)) ([601bc00](https://github.com/petzkod5/JobsDone/commit/601bc002c38fc6e4ce6bd14bd866ab4d632fd621))
* **settings:** configure GitHub polling and toast duration ([b8dbad3](https://github.com/petzkod5/JobsDone/commit/b8dbad3cf6ecbdfed14ad4cad399dbc2b79620ab))


### Bug Fixes

* **release:** retry Apple ticket-service failures ([#13](https://github.com/petzkod5/JobsDone/issues/13)) ([18a69df](https://github.com/petzkod5/JobsDone/commit/18a69dfa8d44900d2780f13adb4156d067f6f045))

## [1.5.0](https://github.com/petzkod5/JobsDone/compare/v1.4.0...v1.5.0) (2026-11-07)


### Features

* configure notification events and ignored repositories ([28f8a3b](https://github.com/petzkod5/JobsDone/commit/28f8a3bda19cc88209d8ad9e6af71616294df5c2))

## [1.4.0](https://github.com/petzkod5/JobsDone/compare/v1.3.0...v1.4.0) (2026-11-07)


### Features

* alert on contributor commits to authored pull requests ([bfc3922](https://github.com/petzkod5/JobsDone/commit/bfc3922eda887d467dcd035c1398ef88c42de31f))


### Bug Fixes

* **release:** drain codesign diagnostics during archive validation ([c05ec39](https://github.com/petzkod5/JobsDone/commit/c05ec3957b8aa5ab9e24a0327d9643fb7e077e41))
* **release:** prepare Developer ID keychain and repair tagged retries ([61bd158](https://github.com/petzkod5/JobsDone/commit/61bd158319e229f7ba387d2e6164ad9c684d598e))
* **release:** prevent SIGPIPE during archive validation ([6c941cb](https://github.com/petzkod5/JobsDone/commit/6c941cb6a556e4090ecf789488e560376c882384))
* **release:** repair Developer ID signing and tagged retries ([d669fcb](https://github.com/petzkod5/JobsDone/commit/d669fcbffb099953d98f9cf1244fe2f4ed86c447))

## [1.3.0](https://github.com/petzkod5/JobsDone/compare/v1.2.0...v1.3.0) (2026-11-07)


### Features

* add Peon portrait toasts and native notification choice ([a4f0e6c](https://github.com/petzkod5/JobsDone/commit/a4f0e6ce6862c4ee295b0ec29e2e03df401f9395))
* add Peon portrait toasts and native notification choice ([c7b17d5](https://github.com/petzkod5/JobsDone/commit/c7b17d5538cfa437374d2c27ff620fcf8d3a7c70))
* automate universal macOS releases and Homebrew publishing ([2154e98](https://github.com/petzkod5/JobsDone/commit/2154e98f567ffe7795cf56177739a9e36483bfb5))
* automate versioned macOS and Homebrew releases ([f6f3c88](https://github.com/petzkod5/JobsDone/commit/f6f3c888a85eccbed7c40881f62e0504a5256104))


### Bug Fixes

* **ci:** require passing PR checks before merging ([964a9d7](https://github.com/petzkod5/JobsDone/commit/964a9d7d74f0ee87c853e25bec181ff2fd6fa311))
* **ci:** validate release PRs at their exact head ([a8027fa](https://github.com/petzkod5/JobsDone/commit/a8027fa5ef2afd43f83445ce4dd25fb7a24b4bb2))
* **release:** resolve draft releases through their numeric ID ([b51d4ed](https://github.com/petzkod5/JobsDone/commit/b51d4ed25a82549d3de276a0f23e141914ee1ae3))
