import path from "node:path";
import {
  captureSettings,
  stageCaptureSettings,
  verifyCaptureArchive,
} from "./capture-settings.mjs";
let phase = "input";
try {
  let input = "";
  for await (const chunk of process.stdin) {
    input += chunk;
    if (Buffer.byteLength(input) > 16384) throw Error();
  }
  const config = JSON.parse(input);
  input = "";
  captureSettings(config);
  if (process.argv[2] === "--validate" && process.argv.length === 3) {
    console.log(
      JSON.stringify({
        status: "capture-settings-input-verified",
        secretValuesIncluded: false,
        providerContacted: false,
      }),
    );
  } else if (process.argv[2] === "--verify" && process.argv.length === 3) {
    phase = "archive-verification";
    console.log(JSON.stringify(await verifyCaptureArchive(config)));
  } else {
    if (process.argv.length !== 2) throw Error();
    phase = "provider-staging";
    console.log(JSON.stringify(
      await stageCaptureSettings(config, {
        directory: path.resolve(
          process.env.LOCALAPPDATA ?? "",
          "Hisaab",
          "Operations",
        ),
        observe: (value) => {
          phase = value;
        },
      }),
    ));
  }
} catch {
  console.log(
    JSON.stringify({
      status: "capture-settings-stopped",
      phase,
      secretValuesIncluded: false,
      captureActivated: false,
      scheduleActivated: false,
    }),
  );
  process.exitCode = 1;
}
