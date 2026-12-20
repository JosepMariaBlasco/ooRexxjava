// The server and the time limits of named-pipes.rex: node named-pipes.js REXX
const fs = require('fs'), net = require('net'), path = require('path');
const { spawn, execFileSync } = require('child_process');
const rexx = process.argv[2], dir = '\\\\.\\pipe\\';
let sunk = [];
// kinds: src writes two lines at once; late, after two seconds; sink only
// reads; duplex writes two lines and reads
function serve(kind, name) {
  return new Promise((done) => {
    const server = net.createServer({ allowHalfOpen: true }, (c) => {
      let got = '';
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
function run(command, args) {
  return new Promise((done) => {
    const c = spawn(`"${command}" ${args.map((a) => `"${a}"`).join(' ')}`, { shell: true, stdio: ['ignore', 'pipe', 'pipe'] });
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
    ['loop', 'src'], ['loop', 'late'], ['lineout', 'sink'], ['writeonly', 'sink'], ['both', 'duplex']];
  for (const [program, kind] of cases) {
    const name = dir + `orx-np-${process.pid}-${++n}`;
    const server = await serve(kind, name);
    sunk = [];
    console.log(`${program} ${kind}: ${await run(rexx, [`np-${program}.rex`, name])}`);
    await new Promise((r) => setTimeout(r, 300));
    if (kind === 'sink' || kind === 'duplex') console.log(`  the server got ${sunk.join(' ') || 'nothing'}`);
    server.close();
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
