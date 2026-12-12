package local.glucopulse.link;

import android.app.*;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.*;
import android.view.*;
import android.view.inputmethod.*;
import android.widget.*;
import java.net.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import org.json.*;

public final class MainActivity extends Activity {
    private static final int BG=0xff101928,CARD=0xff1b293e,SOFT=0xffb5c5dd,MINT=0xff56e4bc,WHITE=0xfff3f6fc,ORANGE=0xffffbb7e;
    private LinearLayout root;
    private TextView status,address,detail,sensor;
    private EditText ip;
    private Button start,login,pair,replace;
    private final Handler ui=new Handler(Looper.getMainLooper());
    private boolean testing;
    private String previous="";
    private int dp(int n){return Math.round(getResources().getDisplayMetrics().density*n);}
    private GradientDrawable shape(int color,int r){
        GradientDrawable d=new GradientDrawable();d.setColor(color);d.setCornerRadius(dp(r));return d;
    }
    private <T extends View>T add(LinearLayout parent,T v,int top,int height){
        LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-1,height<0?-2:dp(height));
        lp.topMargin=dp(top);parent.addView(v,lp);return v;
    }
    private TextView label(LinearLayout parent,String text,int size,int color,boolean bold,int top){
        TextView t=new TextView(this);t.setText(text);t.setTextColor(color);t.setTextSize(size);
        t.setTypeface(Typeface.create("sans-serif"+(bold?"-medium":""),Typeface.NORMAL));
        t.setLineSpacing(dp(2),1);return add(parent,t,top,-1);
    }
    private LinearLayout card(){
        LinearLayout l=new LinearLayout(this);l.setOrientation(LinearLayout.VERTICAL);
        l.setBackground(shape(CARD,20));l.setPadding(dp(18),dp(17),dp(18),dp(18));
        return add(root,l,16,-1);
    }
    private Button button(LinearLayout parent,String s,boolean primary,View.OnClickListener onClick){
        Button b=new Button(this);b.setText(s);b.setAllCaps(false);b.setTextSize(15);
        b.setBackground(shape(primary?MINT:0xff2b405b,13));b.setTextColor(primary?BG:WHITE);
        b.setOnClickListener(onClick);return add(parent,b,12,50);
    }
    @Override public void onCreate(Bundle b){
        super.onCreate(b);
        ScrollView scroll=new ScrollView(this);scroll.setBackgroundColor(BG);
        root=new LinearLayout(this);root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(dp(20),dp(24),dp(20),dp(26));scroll.addView(root);
        scroll.setOnApplyWindowInsetsListener((v,in)->{
            v.setPadding(in.getSystemWindowInsetLeft(),in.getSystemWindowInsetTop(),in.getSystemWindowInsetRight(),in.getSystemWindowInsetBottom());
            return in;
        });
        setContentView(scroll);
        label(root,"GLUCOPULSE    /    LINK",13,MINT,true,0).setLetterSpacing(.12f);
        label(root,"Desktop connection",26,WHITE,true,8);
        label(root,"Via Tailscale  ·  INCY can stay connected",14,SOFT,false,5);
        LinearLayout net=card();
        status=label(net,"",18,WHITE,true,0);
        address=label(net,"",17,MINT,true,8);address.setTextIsSelectable(true);
        detail=label(net,"",14,SOFT,false,7);
        login=button(net,"Sign in to Tailscale",true,v->{
            String link=LinkService.login;
            if(link.startsWith("https://login.tailscale.com/")){
                try{startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(link)));}
                catch(ActivityNotFoundException e){toast("Install a browser to sign in");}
            }
        });
        ip=new EditText(this);ip.setSingleLine(true);ip.setHint("Computer IP · 100.x.x.x");
        ip.setHintTextColor(SOFT);ip.setTextColor(WHITE);ip.setTextSize(16);ip.setId(100);
        ip.setInputType(android.text.InputType.TYPE_CLASS_TEXT|android.text.InputType.TYPE_TEXT_VARIATION_URI|android.text.InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        ip.setImeOptions(EditorInfo.IME_ACTION_DONE);
        ip.setOnEditorActionListener((v,a,event)->{if(a==EditorInfo.IME_ACTION_DONE){submit();return true;}return false;});
        add(net,ip,10,52);
        pair=button(net,"Pair computer",true,v->submit());
        replace=button(net,"Change computer",false,v->new AlertDialog.Builder(this).setTitle("Change computer?")
            .setMessage("Sharing will pause until you pair a computer.").setNegativeButton("Cancel",null)
            .setPositiveButton("Continue",(d,w)->{ip.setText("");command(LinkService.RESTART,null);}).show());
        start=button(net,"Start setup",true,v->{
            if(LinkService.running) command(LinkService.STOP,null);
            else{
                if(Build.VERSION.SDK_INT>=33&&checkSelfPermission("android.permission.POST_NOTIFICATIONS")!=0)
                    requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"},7);
                command(null,null);
            }
        });
        LinearLayout source=card();
        label(source,"Data source   /   xDrip+",17,WHITE,true,0);
        sensor=label(source,"",14,SOFT,false,6);
        button(source,"Check xDrip+",false,v->testSensor());
        label(root,"In xDrip+, turn on xDrip Web Service. Keep Open Web Service off.",14,SOFT,false,18);
        label(root,"Once enabled, sharing starts after a reboot. Stop also turns off automatic startup. Keep xDrip+ alerts on.",13,SOFT,false,10);
        if(getSharedPreferences("link",0).getBoolean("enabled",false)&&!LinkService.running)command(null,null);
    }
    private void toast(String message){Toast.makeText(this,message,Toast.LENGTH_LONG).show();}
    private void submit(){
        String s=ip.getText().toString().trim();
        if(!LinkService.IP.matcher(s).matches()){ip.setError("Enter the widget address, e.g. 100.90.10.8");return;}
        getSystemService(InputMethodManager.class).hideSoftInputFromWindow(ip.getWindowToken(),0);
        command(LinkService.PAIR,s);
    }
    private void command(String action,String value){
        boolean on=!LinkService.STOP.equals(action);
        getSharedPreferences("link",0).edit().putBoolean("enabled",on).apply();
        Intent i=new Intent(this,LinkService.class).setAction(action).putExtra("address",value);
        try{if(on)startForegroundService(i);else stopService(i);}
        catch(RuntimeException e){toast("Android blocked startup. Check background restrictions.");}
    }
    private void testSensor(){
        if(testing)return;testing=true;
        sensor.setText("Checking local web service…");
        new Thread(()->{
            String msg="No response. Check xDrip Web Service.";
            HttpURLConnection c=null;
            try{
                c=(HttpURLConnection)new URL("http://127.0.0.1:17580/sgv.json?count=1").openConnection(Proxy.NO_PROXY);
                c.setConnectTimeout(2500);c.setReadTimeout(3000);c.setInstanceFollowRedirects(false);c.setUseCaches(false);
                try(InputStream in=c.getInputStream()){
                    ByteArrayOutputStream data=new ByteArrayOutputStream();byte[] part=new byte[2048];
                    for(int n;(n=in.read(part))!=-1;){data.write(part,0,n);if(data.size()>65536)throw new IOException();}
                    JSONArray a=new JSONArray(data.toString("UTF-8"));
                    if(a.length()==0)msg="Connected. No readings yet.";
                    else{
                        JSONObject row=a.getJSONObject(0);long date=row.getLong("date");
                        if(row.getInt("sgv")<20||date<=0)msg="Check sensor data in xDrip+.";
                        else if(System.currentTimeMillis()-date>=900000L)msg="Connected. The latest reading is at least 15 minutes old.";
                        else msg="Reading received at "+android.text.format.DateFormat.format("HH:mm",date);
                    }
                }
            }catch(Exception ignored){}finally{if(c!=null)c.disconnect();}
            final String result=msg;
            ui.post(()->{testing=false;sensor.setText(result);sensor.setTextColor(result.startsWith("Reading")?MINT:ORANGE);});
        },"xDrip check").start();
    }
    private final Runnable tick=new Runnable(){public void run(){
        boolean on=LinkService.running,ready=!LinkService.computer.isEmpty(),wait=LinkService.waiting;
        String current=LinkService.text+"|"+LinkService.phone+"|"+LinkService.computer+"|"+on+"|"+wait+"|"+LinkService.login.isEmpty();
        ui.postDelayed(this,800);
        if(current.equals(previous))return;
        previous=current;
        status.setText(LinkService.text);status.setTextColor(ready?MINT:WHITE);
        address.setVisibility(LinkService.phone.isEmpty()?View.GONE:View.VISIBLE);
        address.setText("Phone IP   "+LinkService.phone);
        detail.setText(ready?"Paired computer  "+LinkService.computer+"\nEnter the phone IP in the desktop widget.":wait?
            "Enter the address shown as “This Mac” or “This PC” in GlucoPulse Link.":on?
            "Use the same Tailscale account as on your computer.":"Open GlucoPulse Link on your computer. Sign in with the same account on both devices.");
        login.setVisibility(LinkService.login.isEmpty()?View.GONE:View.VISIBLE);
        ip.setVisibility(wait?View.VISIBLE:View.GONE);pair.setVisibility(wait?View.VISIBLE:View.GONE);
        replace.setVisibility(ready?View.VISIBLE:View.GONE);
        start.setText(on?"Stop":"Start setup");start.setBackground(shape(on?0xff2b405b:MINT,13));start.setTextColor(on?WHITE:BG);
    }};
    @Override protected void onResume(){super.onResume();tick.run();testSensor();}
    @Override protected void onPause(){ui.removeCallbacks(tick);super.onPause();}
}
