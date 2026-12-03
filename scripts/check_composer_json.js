const fs = require('fs');
const path = require('path');
const file = path.join(__dirname, '..', 'backend', 'composer.json');
const data = JSON.parse(fs.readFileSync(file, 'utf8'));
for (const key of ['name', 'require', 'autoload']) {
  if (!(key in data)) throw new Error(`Missing composer key: ${key}`);
}
if (!data.require.php) throw new Error('Missing PHP constraint');
console.log(`composer.json: PASS (PHP ${data.require.php})`);
