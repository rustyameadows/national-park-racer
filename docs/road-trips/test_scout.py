import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import scout


class LookupTest(unittest.TestCase):
    def test_whole_trip(self):
        for trip in scout.read(scout.ROOT / 'catalog.json')['trips']:
            result = scout.lookup(trip['id'])
            self.assertEqual([r['task'] for r in result['tasks'] if 'order' in r],
                             ['stop.'+s['id']+'.research' for s in trip['stops']])

    def test_aliases_and_overrides(self):
        for query, key in [('Jumbo Rocks', 'joshua-tree'), ('Mugwee Dugway', 'moki-dugway'),
                           ('Smokies', 'great-smoky-mountains'), ('Hall of Mosses', 'olympic')]:
            self.assertIn('stop.'+key+'.research', [r['task'] for r in scout.lookup(query)['tasks']])
        r = scout.lookup('Amboy Crater')['tasks'][0]
        self.assertEqual((r['race'],r['explore']), ('AMBO','AMBO'))
        r = scout.lookup('Yellowstone')['tasks']
        self.assertTrue(any(a['task']=='area.yellowstone.survey' and 'explore' not in a for a in r))
        self.assertTrue(any(a.get('code')=='YELL' for a in scout.lookup('Yellowstone')['archive']))

    def test_research_units(self):
        def stops(name):
            return [r for r in scout.lookup(name)['tasks'] if 'order' in r]
        self.assertEqual([r['code'] for r in stops('Blue Ridge')], ['SHEN','BLRI','BLRI','GRSM'])
        self.assertEqual([r['order'] for r in stops('BLRI')], [2,3])
        self.assertEqual([r['order'] for r in stops('SHEN')], [1])
        self.assertEqual([r['order'] for r in stops('Abbott Lake')], [2])
        self.assertEqual([r['order'] for r in stops('Rough Ridge')], [3])
        self.assertEqual([r['order'] for r in stops('Roaring Fork')], [4])
        self.assertEqual([r['code'] for r in scout.lookup('MORA')['archive']], ['MORA'])
        self.assertTrue(any(r.get('code')=='OLYM' for r in scout.lookup('Mora Road')['archive']))

    def test_unlisted_and_safety(self):
        with self.assertRaises(ValueError):
            scout.lookup('  ')
        q = 'Unlisted Island'
        self.assertEqual(scout.query_slug('../Unlisted / Island'), 'unlisted-island')
        self.assertFalse(scout.lookup(q)['tasks'])
        with tempfile.TemporaryDirectory() as root:
            root = Path(root)/'docs/road-trips'
            root.mkdir(parents=True)
            with patch.object(scout, 'ROOT', root):
                for file in ['catalog.json','leads.json']:
                    (root/file).write_bytes((scout.board.ROOT/file).read_bytes())
                brief = root/'research/lead/unlisted-island/brief.md'
                brief.parent.mkdir(parents=True)
                brief.write_text('# Unlisted Island\n')
                self.assertEqual(scout.lookup(q)['archive'][0]['name'], q)

    def test_writer(self):
        with tempfile.TemporaryDirectory() as base:
            root = Path(base)
            (root/'brief-template.md').write_text('# Draft\nBody\n')
            r = dict(task='stop.abc.research', name='ABC', brief='docs/road-trips/research/abc/brief.md',
                     owner='raven', assignment='claimed')
            with self.assertRaises(ValueError):
                scout.start(r, 'someone-else',root)
            self.assertFalse((root/'research').exists())
            scout.start(r,'raven',root)
            with self.assertRaises(FileExistsError):
                scout.start(r,'raven',root)
            self.assertIn('Body',(root/'research/abc/brief.md').read_text())


if __name__ == '__main__':
    unittest.main()
