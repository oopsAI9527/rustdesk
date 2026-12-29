# as alice in her session: scale.sh <scale of the last output>
q(){ xfconf-query -c displays -p "$1" -n -t "$2" -s "$3"; }
x=0; i=0; outs=$(xrandr | awk '/ connected/{print $1}'); last=$(echo "$outs" | tail -1)
for o in $outs; do
 r=$(xrandr | awk -v o=$o '$1==o{f=1;next} f{print $1;exit}'); rate=$(xrandr | awk -v o=$o '$1==o{f=1;next} f{gsub(/[*+]/,"",$2);print $2;exit}')
 s=1.0; [ $o = $last ] && s=$1
 q /Default/$o string $o; q /Default/$o/Active bool true; q /Default/$o/Resolution string $r; q /Default/$o/RefreshRate double $rate; q /Default/$o/Rotation int 0; q /Default/$o/Reflection string 0; q /Default/$o/Position/X int $x; q /Default/$o/Position/Y int 0; q /Default/$o/Primary bool $([ $i = 0 ] && echo true || echo false)
 for k in Scale Scale/X Scale/Y; do q /Default/$o/$k double $s; done; x=$((x+${r%x*})); i=$((i+1)); done
xfconf-query -c displays -p /Schemes/Apply -n -t string -s Default; sleep 6
dpkg -l xfce4-settings | awk '/^ii/{print $2,$3}'; xwininfo -root | grep geometry; xrandr --listmonitors | tail -n +2; xset q >/dev/null; xset s off -dpms
