"""Repeatable camera questions. Input targets are subjects, never claimed camera GPS.

Name, road, road station (m), subject (E, N, height above datum or None for
bare earth), additional height (m), picture or agency key, interpretation.
The road station is the virtual observer. Heading convention is clockwise
from grid north. Side views deliberately include the direction back uphill.
"""
VIEWS = {
 'AKAK':[
  ('Field approach','approach',4580,(274722,2196620,None),6,'20260928Rainforest','Tree line behind the agricultural opening.'),
  ('Kahūnā Falls','falls',123,(274496,2197139,318),0,'kahuna','A narrow break between crowns on the far side of the stream.'),
  ('Upper lip','falls',355,(274215,2196695,373),1,'framing','Check the first sight of white water between tall trees.'),
  ('Plunge pool','falls',402,(274235,2196708,238.28),1,'drop','Lower target deliberately tests the filled-in DEM wall.'),
  ('ʻAkaka Falls','falls',416,(274224,2196700,309),0,'drop','Full height of the drop is a separate reconstruction.'),
  ('Fern bank','falls',561,(274516,2196764,None),3,'rill','Detail check across the low bridge.'),
 ],
 'HILO':[
  ('Bay opening','garden',205,(282550,2183140,0),.3,'bay','Low sea horizon behind the seawall.'),
  ('Garden crossing','garden',393,(283231,2182560,1.7),4.2,'shelter','Inside the bend. Look right through the trees.'),
  ('Waihonu Pond','red',85,(283231,2182560,1.7),3.8,'lantern','Closer view from the garden path.'),
  ('Mokuola','pier',132,(283208,2182864,2),6,'hilcoastal','Bridge bearing uses the observed shorelines.'),
  ('Reverse view','islet',149,(283286,2182745,2),5,'lawn','Return from the island looking past the landing.'),
  ('Banyan Drive','peninsula',258,(283614,2182698,None),8,'hilcoastal','Eastern buildings and tree canopies alternate.'),
 ],
 'HAVO':[
  ('Western rim','rim',240,(260198,2147411,None),3,'kil20260423','Bare ground at the Halemaʻumaʻu label.'),
  ('Kīlauea Overlook','west',309,(261005,2148005,None),3,'kil20260423','Move off the road to read the nested rims.'),
  ('Trail above the west wall','craterTrail',283,(260198,2147411,None),3,'kil20260423','Foreground rim and the dark inner depression beyond.'),
  ('Across the nested rims','craterTrail',608,(261005,2148005,None),3,'kil20260423','Walk beyond the parking spur to look across the lower rim.'),
  ('Steam Vents','rim',2880,(261968,2149988,None),14,'steam','Grass and intermittent white vapour.'),
  ('Wahinekapu','vent',156,(261005,2148005,None),3,'steam','Aim across the caldera from the end of the path.'),
  ('Kīlauea Iki Overlook','ikiRoad',58,(263387,2147971,None),1,'iki','Look across the cooling floor towards Puʻupuaʻi.'),
  ('Crater floor','iki',1135,(264470,2148456,None),4,'cone','Reverse check up towards the rim.'),
  ('Puʻupuaʻi','cone',13,(263387,2147971,None),2,'cone','Bare cinders bound the forest edge.'),
 ],
 'COCR':[
  ('Puhimau','puhimau',37,(263791,2145842,None),1,'cocname5/363502','Look north across the pit from the short arc.'),
  ('Upper flows','chain',5205,(266435,2143050,None),2,'monaer','Crater and forest interrupted by a narrow black tongue.'),
  ('Kealakomo','pali',67,(273576,2135387,None),2,'lookout','Check the descent below the platform.'),
  ('High return','chain',19410,(274548,2135850,None),2,'pali','Road runs back under the upper traverse.'),
  ('Escarpment','chain',26300,(274219,2136800,None),1,'return','Turn the camera uphill for the long face of Hōlei Pali.'),
  ('Coast','chain',28950,(278950,2134180,0),1,'ocean','Low breakers to the right of the racing line.'),
  ('Road end','chain',30045,(279602,2134740,0),1,'coastcoastal','The cliff hides the near water. No standing sea arch.'),
 ],
}
