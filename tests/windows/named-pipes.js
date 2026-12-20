// The server and the time limits of named-pipes.rex: node named-pipes.js REXX
const fs = require('fs'), net = require('net'), path = require('path');
const { spawn, execFileSync } = require('child_process');
const rexx = process.argv[2], dir = '\\\\.\\pipe\\';
let sunk = [], connections = 0;
// kinds: src writes two lines at once; late, after two seconds; sink only
// reads; duplex writes two lines and reads
function serve(kind, name) {
  return new Promise((done) => {
    const server = net.createServer({ allowHalfOpen: true }, (c) => {
      let got = '';
      connections++;
      c.on('error', () => {});
      c.on('data', (d) => { got += d; });
      c.on('close', () => { sunk.push(JSON.stringify(got)); });
      c.on('end', () => c.end());
      const send = () => { c.write('one\r\ntwo\r\n'); if (kind !== 'duplex') c.end(); };
      if (kind === 'late') setTimeout(send, 2000); else if (kind !== 'sink') send();
    });
    server.listen(name, () => done(server));
  });
}
// the arguments go without quotes: native rexx.exe gives them to the program as they are written
function run(command, args) {
  return new Promise((done) => {
    const c = spawn(`"${command}" ${args.join(' ')}`, { shell: true, stdio: ['ignore', 'pipe', 'pipe'] });
    let out = '', err = '', late = '';
    c.stdout.on('data', (d) => { out += d; }); c.stderr.on('data', (d) => { err += d; });
    const t = setTimeout(() => {
      late = ' TIMEOUT';
      try { execFileSync('taskkill', ['/T', '/F', '/PID', String(c.pid)], { stdio: 'ignore' }); } catch (e) { }
    }, 12000);
    c.on('close', (code) => { clearTimeout(t); done(`rc ${code}${late} | ${out.trim().split(/\r?\n/).join(' | ')}${err ? ' | err ' + err.trim().split(/\r?\n/).slice(0, 3).join(' / ') : ''}`); });
  });
}
(async () => {
  let n = 0;
  const cases = [['open', 'src'], ['open', 'late'], ['bifs', 'src'], ['bifs', 'late'], ['linein', 'src'], ['charin', 'src'],
    ['loop', 'src'], ['loop', 'late'], ['lineout', 'sink'], ['writeonly', 'sink'], ['both', 'duplex'],
    ['exists', 'sink'], ['waited', 'src'], ['waited', 'duplex'], ['size', 'src'], ['slashes', 'src']];
  for (const [program, kind] of cases) {
    const name = dir + `orx-np-${process.pid}-${++n}`;
    const server = await serve(kind, name);
    sunk = []; connections = 0;
    console.log(`${program} ${kind}: ${await run(rexx, [`np-${program}.rex`, name])}`);
    await new Promise((r) => setTimeout(r, 300));
    if (kind === 'sink' || kind === 'duplex') console.log(`  the server got ${sunk.join(' ') || 'nothing'}`);
    console.log(`  connections ${connections}`);
    server.close();
  }
  // a pipe that does not exist, and one whose only instance is taken
  const mask = (s, name) => s.split(name).join('PIPE');
  const none = dir + `orx-np-${process.pid}-none`;
  console.log(`fail missing: ${mask(await run(rexx, ['np-fail.rex', none]), none)}`);
  const busy = `orx-np-${process.pid}-busy`;
  const ps = spawn('powershell', ['-NoProfile', '-Command', `$p = New-Object System.IO.Pipes.NamedPipeServerStream('${busy}', [System.IO.Pipes.PipeDirection]::InOut, 1);
    'ready'; $p.WaitForConnection(); Start-Sleep 60`], { stdio: ['ignore', 'pipe', 'inherit'] });
  await new Promise((r) => ps.stdout.once('data', r));
  const held = net.connect(dir + busy);
  held.on('error', () => {});
  await new Promise((r) => held.once('connect', r));
  console.log(`fail busy: ${mask(await run(rexx, ['np-fail.rex', dir + busy]), dir + busy)}`);
  held.destroy(); ps.kill();
  // servers that go one way only, with one instance
  for (const [way, programs] of [['Out', ['linein', 'both']], ['In', ['lineout', 'writeonly']]]) {
    for (const program of programs) {
      const one = `orx-np-${process.pid}-${way}-${program}`;
      const s = spawn('powershell', ['-NoProfile', '-Command', `$p = New-Object System.IO.Pipes.NamedPipeServerStream('${one}', [System.IO.Pipes.PipeDirection]::${way}, 1);
        'ready'; $p.WaitForConnection(); ` + (way === 'Out'
          ? `$b = [Text.Encoding]::ASCII.GetBytes("one\`r\`ntwo\`r\`n"); $p.Write($b, 0, $b.Length); $p.WaitForPipeDrain(); $p.Dispose()`
          : `$t = (New-Object System.IO.StreamReader($p)).ReadToEnd(); 'got ' + ($t -replace "\`r\`n", '/')`)], { stdio: ['ignore', 'pipe', 'inherit'] });
      let said = '';
      s.stdout.on('data', (d) => { said += d; });
      await new Promise((r) => s.stdout.once('data', r));
      console.log(`${program}, a server ${way}: ${mask(await run(rexx, [`np-${program}.rex`, dir + one]), dir + one)}`);
      await new Promise((r) => setTimeout(r, 500));
      console.log(`  the server: ${said.trim().split(/\r?\n/).slice(1).join(' | ')}`);
      s.kill();
    }
  }
  // what Node itself does with such a descriptor
  fs.writeFileSync('np-node.js', `const fs = require('fs'), name = process.argv[2], position = process.argv[3] === 'null' ? null : 0;
    const t = (f) => { try { return f(); } catch (e) { return e.code; } };
    const fd = fs.openSync(name, 'r+'), s = fs.fstatSync(fd), b = Buffer.alloc(99);
    console.log(process.version, 'mode', s.mode.toString(8), 'isFIFO', s.isFIFO(), 'size', s.size,
      'read', t(() => JSON.stringify(b.toString('latin1', 0, fs.readSync(fd, b, 0, 4, position)))),
      'then', t(() => JSON.stringify(b.toString('latin1', 0, fs.readSync(fd, b, 0, 99, position === null ? null : 4)))),
      'write', t(() => fs.writeSync(fd, b, 0, 4, position)));`);
  for (const position of [null, 0]) {
    const name = dir + `orx-np-${process.pid}-${++n}`;
    await serve('src', name);
    console.log(`node, position ${position}: ` + await run(process.execPath, [path.resolve('np-node.js'), name, String(position)]));
  }
  process.exit(0);
})();
