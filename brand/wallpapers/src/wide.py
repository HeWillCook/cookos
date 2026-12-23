# counter/Chip-City-Wide.png: the full-size Chip City render, cropped to 16:9 and graded again.
import numpy as np
from grade import grade
grade(np.load('raw/city.npy')[122:1742],'out/city_wide.png',exposure=1.05,bloom=.11,vig=.4,calm=(.035,.15,.42))
