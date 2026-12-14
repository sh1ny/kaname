## MODIFIED Requirements

### Requirement: The web build is skwasm with a CanvasKit fallback
The app's release web build SHALL be a wasm build. A browser that supports WasmGC and WebGL and that Flutter's loader allows by default (Chromium-based browsers) SHALL get the app compiled to WebAssembly with the skwasm renderer. Every other browser SHALL get the app compiled to JavaScript with the CanvasKit renderer, from the same build output. The local web build task, the CI web build and the stack's build SHALL each produce this build.

#### Scenario: Wasm build with its fallback
- **WHEN** the web build task runs
- **THEN** the build output holds the WebAssembly entry point with its JavaScript support module and the JavaScript entry point, and its build configuration lists a WebAssembly build with the skwasm renderer first and a JavaScript build with the CanvasKit renderer after it

#### Scenario: Chromium browser
- **WHEN** the web app is opened from the stack in a Chromium-based browser with WasmGC and WebGL
- **THEN** the page loads the WebAssembly entry point and the skwasm engine, and the app shows its first screen

#### Scenario: Browser that gets the fallback
- **WHEN** the web app is opened in a browser that lacks WasmGC or WebGL, or whose engine the loader does not allow (such as Firefox or Safari by default)
- **THEN** the page loads the JavaScript entry point and the CanvasKit engine instead, shows its first screen, and loads no file from another host except public EVE portraits and logos

#### Scenario: CI and stack builds
- **WHEN** CI's web build job or the stack's build produces the web app
- **THEN** it produces the same wasm build and runs the web build check on its output, and the job fails if the check fails

#### Scenario: Code only one compiler accepts
- **WHEN** app code compiles with one of dart2wasm and dart2js but the other rejects it
- **THEN** the web build task exits non-zero, because both builds ship from one output

#### Scenario: Optional pictures do not supply app assets
- **WHEN** the first screen is an account page on either renderer
- **THEN** the application, renderer files, fonts and other bundled assets still load from the install, with only public EVE portraits and logos eligible to come directly from the image host
- **AND** if the image requests fail the account still works with initials and tickers
