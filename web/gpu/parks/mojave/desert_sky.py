"""Wind, light and aspect. Bearing clockwise from north, base elevation,
angular half span, amount of lift, displacement of crown, optical density
and billow seed. The columns use the same physical light as the ground.
"""
import subprocess,sys
from pathlib import Path
from desert_survey import Desert
from desert_lines import SUN

BANKS={
# Long cloud street over the Bristol basin, with a notch in the west
# for the black lip and the view down National Trails Highway.
'AMBO':[
 (20,4,17,.37,-.31,.60,814),(52,3,15,.43,.32,.54,87),(79,6,12,.48,.15,.56,946),
 (127,4,16,.44,.36,.64,37),(147,4,13,.48,.36,.62,64),(181,5,20,.32,-.34,.67,411),
 (210,3,18,.27,.28,.56,188),(285,5,16,.31,.28,.51,991),(322,3,19,.38,-.28,.59,642),
 (11,15,13,.69,.29,.98,645),(31,18,4,.43,.22,.85,614),(71,14,21,.66,.15,.92,441),
 (101,14,6,.54,.38,.87,836),(143,13,11,.52,.27,.96,596),(172,14,18,.57,.39,.99,262),
 (195,15,6,.59,-.21,.9,375),(233,13,17,.58,.28,.96,52),(253,14,6,.41,-.22,.96,74),
 (297,13,18,.73,.25,1.,193),(335,17,11,.52,.3,.89,89),
 (104,31,11,.35,-.33,.87,403),(210,34,18,.63,.36,.97,510),(331,33,13,.47,.36,.81,592)],
# Thin bright banks gather past the big dune. Leave plenty of cobalt
# around the sunlit crest. Broader shade to the east over the mountains.
'KELS':[
 (3,3,15,.24,-.4,.44,15),(34,4,11,.41,-.41,.69,137),(85,7,18,.47,.31,.68,1379),
 (109,4,16,.58,.33,.78,674),(163,4,20,.38,.17,.69,207),(203,5,12,.34,.28,.65,644),
 (259,6,13,.48,-.15,.7,340),(290,5,19,.32,.22,.57,250),(340,4,13,.37,.19,.62,291),
 (21,13,12,.33,.36,.95,729),(59,16,7,.39,.12,.92,395),(96,14,18,.65,.32,.92,631),
 (128,14,9,.39,.26,.96,807),(175,16,18,.65,.24,.94,2012),(240,14,12,.42,-.17,.94,292),
 (269,19,6,.36,.08,.85,191),(297,14,13,.42,.4,.99,49),(329,16,6,.28,.07,.92,192),
 (9,35,14,.49,-.47,.88,206),(135,33,14,.62,.33,.91,604),(272,32,11,.38,.16,.84,1363)],
# Drier than the two Mojave locations. White wisps above the Palette,
# higher billows over the mountains seen looking back across the salt.
'ARTD':[
 (7,5,18,.34,.21,.63,117),(42,6,9,.43,.17,.67,633),(90,3,18,.33,.26,.63,89),
 (187,4,16,.37,-.42,.54,127),(223,4,20,.44,.37,.61,98),(266,7,13,.47,.31,.56,720),
 (311,4,16,.31,.33,.66,383),(350,4,15,.47,.12,.58,598),
 (25,14,7,.51,.27,.94,212),(71,19,16,.36,.39,.94,171),(99,20,5,.27,.18,.91,875),
 (143,13,14,.51,.26,.98,901),(183,14,7,.54,.31,.85,48),(212,16,21,.55,-.32,.98,221),
 (249,13,8,.39,-.41,.94,660),(286,14,16,.42,.41,.94,140),(332,16,12,.53,.36,.94,97),
 (117,33,9,.27,.37,.95,155),(261,34,16,.54,.4,1.,109)]
}

if __name__=='__main__':
    executable=Path(sys.argv[1]).resolve()
    for k in sys.argv[2:] or BANKS:
        target=Desert(k).folder
        data=target/'clouds.txt'
        data.write_text(''.join(' '.join(map(str,p))+'\n' for p in [SUN[k],*BANKS[k]]))
        subprocess.run([executable,'4608',target/'cumulus.bin',data],check=True)
        print('Light',k,flush=True)
