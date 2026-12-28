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

    def test_survey_launches(self):
        for key, race, explore in [('Amboy Crater', 'AMBO', 'AMBO'), ('Kelso Dunes', 'KELS', 'KELS'),
                                   ('Artists Drive', 'ARTD', 'ARTD'), ('Smokies', 'GRSM', 'SMKY')]:
            with self.subTest(place=key):
                result = scout.lookup(key)
                stops = [r for r in result['tasks'] if 'order' in r]
                self.assertEqual([(s['race'],s['explore']) for s in stops], [(race,explore)])
                self.assertIn(race, [r.get('code') for r in result['archive']])

    def test_canyon_country(self):
        codes = ['GOOS','VALL','MOKI','NABR']
        for trip in ['Canyon Country', 'San Juan County']:
            stops = [r for r in scout.lookup(trip)['tasks'] if 'order' in r]
            self.assertEqual([(r['race'],r['explore']) for r in stops], [(c,c) for c in codes])
            self.assertTrue(all(r['saved'] and r['study']=='geography/fieldwork/canyon-country/README.md'
                                for r in stops))
        for name, code in zip(['San Juan River','Castle Butte','Mugwee Dugway','Sipapu Bridge'], codes):
            with self.subTest(name=name):
                rec = scout.lookup(name)
                self.assertEqual([r['race'] for r in rec['tasks'] if 'order' in r], [code])
                self.assertIn(code,[r.get('code') for r in rec['archive']])

    def test_grand_staircase(self):
        runs = [('BRCA','AMPH'),('HOGB','HOGB'),('LCYN','LCYN'),('BURR','BURR')]
        stops = [r for r in scout.lookup('The Grand Staircase')['tasks'] if 'order' in r]
        self.assertEqual([(r['race'],r['explore']) for r in stops],runs)
        self.assertTrue(all(r['saved'] and r['study']=='geography/fieldwork/grand-staircase/README.md'
                            for r in stops))
        for name,pair in zip(['Queen’s Garden','Escalante Natural Bridge','Slickrock camp','Waterpocket Fold'],runs):
            with self.subTest(name=name):
                found = scout.lookup(name)
                rows = [r for r in found['tasks'] if 'order' in r]
                self.assertEqual([(r['race'],r['explore']) for r in rows],[pair])
                self.assertIn(pair[0], [r.get('code') for r in found['archive']])

    def test_california(self):
        runs = [('REDW','BALD'),('MEND','MEND'),('PSUR','PSUR'),('LEOC','LEOC')]
        for trip in ('California Dreamin’','California Dreaming'):
            stops = [r for r in scout.lookup(trip)['tasks'] if 'order' in r]
            self.assertEqual([(r['race'],r['explore']) for r in stops],runs)
            self.assertTrue(all(r['saved'] and r['study']=='geography/fieldwork/california-dreamin/README.md'
                                for r in stops))
        for name,pair in zip(['Bald Hills Road','Heeser Drive','Bixby Creek Bridge','Arroyo Sequit'],runs):
            with self.subTest(name=name):
                found = scout.lookup(name)
                rows = [r for r in found['tasks'] if 'order' in r]
                self.assertEqual([(r['race'],r['explore']) for r in rows],[pair])
                self.assertIn(pair[0], [r.get('code') for r in found['archive']])

    def test_grand_canyon_country(self):
        runs = [('WACA','WACA'),('SUCR','BONI'),('WUPA','WUPA'),('GRCA','GRCA')]
        stops = [r for r in scout.lookup('Grand Canyon Country')['tasks'] if 'order' in r]
        self.assertEqual([(r['race'],r['explore']) for r in stops],runs)
        self.assertTrue(all(r['saved'] and r['study']=='geography/fieldwork/grand-canyon-country/README.md'
                            for r in stops))
        for name,pair in zip(['Walnut Canyon Road','Bonito Lava Flow','Doney Mountain','Duck on a Rock'],runs):
            with self.subTest(name=name):
                rows = [r for r in scout.lookup(name)['tasks'] if 'order' in r]
                self.assertEqual([(r['race'],r['explore']) for r in rows],[pair])

    def test_big_bend(self):
        codes = ['BOQU', 'CHIS', 'ROSS', 'ELEN']
        for name in ('Big Bend', 'BIBE', 'Far West Texas'):
            with self.subTest(place=name):
                rows = scout.lookup(name)['tasks']
                stops = [r for r in rows if 'order' in r]
                self.assertEqual([(r['race'],r['explore']) for r in stops], [(k,k) for k in codes])
                self.assertTrue(all(r['code']=='BIBE' and r['saved'] and
                                    r['study']=='geography/fieldwork/big-bend/README.md' for r in stops))
        for landmark, code in zip(['Boquillas Overlook','Panther Pass','Sotol Vista','Old Maverick Road'], codes):
            with self.subTest(landmark=landmark):
                stops = [r for r in scout.lookup(landmark)['tasks'] if 'order' in r]
                self.assertEqual([r['race'] for r in stops], [code])

    def test_stale_study_table(self):
        source = """enum RoadStudy: String, CaseIterable {
            case one = "boquillas-canyon", two = "chisos-basin"
            var index: Int { Self.allCases.firstIndex(of:self)! }
            var code: String { [ "BOQU", "CHIS" ][index] }
        }"""
        catalog = scout.read(scout.ROOT / 'catalog.json')
        parks = scout.read(scout.ARCHIVE / 'index/catalog.json')['parks']
        self.assertEqual(scout.study_codes(source, catalog, parks),
                         {'boquillas-canyon': 'BOQU', 'chisos-basin': 'CHIS'})
        for replacement in ('"BOQU"', 'nil', '"CHIS", "ROSS"', '"ELEN"'):
            with self.subTest(code=replacement), self.assertRaises(ValueError):
                scout.study_codes(source.replace('"CHIS"', replacement), catalog, parks)
        with self.assertRaises(ValueError):
            scout.study_codes(source.replace('var code:', 'var destination:'), catalog, parks)

    def test_mojave_trip(self):
        stops = [r for r in scout.lookup('Mojave Madness')['tasks'] if 'order' in r]
        self.assertEqual([r['race'] for r in stops], ['JOTR', 'AMBO', 'KELS', 'ARTD'])
        self.assertEqual([r['code'] for r in stops], ['JOTR', 'AMBO', 'MOJA', 'DEVA'])
        self.assertTrue(all(r['saved'] and r['study']=='geography/fieldwork/mojave/README.md'
                            for r in stops))
        self.assertEqual([r['order'] for r in scout.lookup('Mojave National Preserve')['tasks']
                          if 'order' in r], [3])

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
