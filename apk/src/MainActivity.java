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
import android.text.*;
import org.json.*;

public final class MainActivity extends Activity {
    private int BG=0xff18181b,CARD=0xff242427,SOFT=0xffc4c4ca,MINT=0xff56e4bc,WHITE=0xfffafafa,ORANGE=0xffffbb7e;
    private LinearLayout root;
    private TextView status,address,detail,sensor,help,route;
    private EditText ip;
    private CheckBox betaUpdates;
    private Button start,login,pair,checkUpdates,release;
    private TextView updateStatus;
    private Button resumeAlert;
    private String previousUpdate="";
    private LinearLayout computers;
    private int secondary=0xff35353a,ink,accent;
    private SharedPreferences prefs;
    private int revision=-1;
    private boolean saved;
    private int contrast(int color){
        return Color.luminance(color)>.179?Color.BLACK:Color.WHITE;
    }
    private void style(Button button,boolean primary){
        int fill=primary?accent:secondary;
        button.setBackground(new android.graphics.drawable.RippleDrawable(
            android.content.res.ColorStateList.valueOf(0x337f8799),shape(fill,12),null));
        button.setTextColor(primary?ink:WHITE);
    }
    private void chooseAccent(){
        LinearLayout colors=new LinearLayout(this);
        colors.setPadding(dp(24),dp(10),dp(24),0);
        colors.setOrientation(LinearLayout.VERTICAL);
        View sample=add(colors,new View(this),0,44);
        EditText field=add(colors,new EditText(this),6,48);
        field.setSingleLine();
        field.setHint("#12ABCD");
        SeekBar[] sliders=new SeekBar[3];
        int[] labels={R.string.red,R.string.green,R.string.blue};
        for(int i=0;i<3;i++){
            label(colors,getString(labels[i]),14,WHITE,true,4);
            SeekBar slider=sliders[i]=add(colors,new SeekBar(this),0,44);
            slider.setContentDescription(getString(labels[i]));
            slider.setMax(255);
            slider.setOnSeekBarChangeListener(new SeekBar.OnSeekBarChangeListener(){
                public void onStartTrackingTouch(SeekBar s){}
                public void onStopTrackingTouch(SeekBar s){}
                public void onProgressChanged(SeekBar s,int progress,boolean user){
                    if(user)field.setText(String.format("#%02X%02X%02X",
                        sliders[0].getProgress(),sliders[1].getProgress(),sliders[2].getProgress()));
                }
            });
        }
        field.addTextChangedListener(new TextWatcher(){
            public void beforeTextChanged(CharSequence s,int start,int count,int after){}
            public void onTextChanged(CharSequence s,int start,int before,int count){}
            public void afterTextChanged(Editable s){
                String hex=s.toString().trim();
                if(!hex.matches("#?[a-fA-F0-9]{6}"))return;
                int color=Color.parseColor(hex.startsWith("#")?hex:"#"+hex);
                sample.setBackground(shape(color,10));
                sliders[0].setProgress(Color.red(color));
                sliders[1].setProgress(Color.green(color));
                sliders[2].setProgress(Color.blue(color));
            }
        });
        field.setText(String.format("#%06X",accent&0xffffff));field.selectAll();
        AlertDialog dialog=new AlertDialog.Builder(this).setTitle(R.string.accent)
            .setView(colors).setNegativeButton(R.string.cancel,null)
            .setPositiveButton(android.R.string.ok,null).show();
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v->{
            String hex=field.getText().toString().trim();
            if(!hex.matches("#?[a-fA-F0-9]{6}")){field.setError("#12ABCD");return;}
            prefs.edit().putInt("accent",Color.parseColor(hex.startsWith("#")?hex:"#"+hex)).apply();
            dialog.dismiss();recreate();
        });
    }
    private void change(String key,Boolean enabled){
        try{
            JSONObject list=Devices.load(this);
            if(enabled==null){list.remove(key);LinkService.requests.remove(key);}
            else list.getJSONObject(key).put("enabled",enabled);
            Devices.save(this,list);
            if(LinkService.running)command(LinkService.REFRESH,null);
        }catch(Exception e){toast(getString(R.string.storage));}
        drawDevices();
    }
    private final java.util.Map<String,TextView> seen=new java.util.HashMap<>();
    private boolean ru(){return Language.current(this).equals("ru");}
    private String tr(String en,String russian){return ru()?russian:en;}
    private void rename(String key,String old){
        EditText name=new EditText(this);
        name.setSingleLine(true);
        name.setFilters(new InputFilter[]{new InputFilter.LengthFilter(32)});
        name.setText(old);
        new AlertDialog.Builder(this).setTitle(key).setView(name).setNegativeButton(android.R.string.cancel,null)
            .setPositiveButton(android.R.string.ok,(d,w)->{
                try{
                    JSONObject list=Devices.load(this);
                    list.getJSONObject(key).put("name",name.getText().toString().trim());
                    Devices.save(this,list);
                    drawDevices();
                }catch(Exception e){toast(getString(R.string.storage));}
            }).show();
    }
    private void drawDevices(){
        revision=Devices.revision;
        computers.removeAllViews();seen.clear();
        try{
            JSONObject list=Devices.load(this);
            saved=list.length()>0;
            if(!saved)label(computers,getString(R.string.address_help),14,SOFT,false,8);
            for(java.util.Iterator<String> it=list.keys();it.hasNext();){
                String key=it.next();
                LinearLayout row=add(computers,new LinearLayout(this),4,-1);
                CheckBox box=new CheckBox(this);
                String name=list.getJSONObject(key).optString("name","");
                box.setText(name.isEmpty()?key:name);box.setMaxLines(2);box.setTextSize(16);box.setTextColor(WHITE);
                box.setTypeface(Typeface.MONOSPACE);
                box.setButtonTintList(android.content.res.ColorStateList.valueOf(MINT));
                box.setChecked(list.getJSONObject(key).getBoolean("enabled"));
                box.setOnClickListener(v->change(key,box.isChecked()));
                row.addView(box,new LinearLayout.LayoutParams(0,dp(48),1));
                Button edit=button(row,"✎",false,v->rename(key,name));
                edit.setContentDescription(tr("Rename","Переименовать"));
                edit.setLayoutParams(new LinearLayout.LayoutParams(dp(48),dp(48)));
                TextView activity=label(computers,"",13,SOFT,false,0);
                activity.setTag(box);
                seen.put(key,activity);
                Button remove=button(row,"×",false,v->new AlertDialog.Builder(this)
                    .setTitle(R.string.remove).setMessage(key).setNegativeButton(R.string.cancel,null)
                    .setPositiveButton(R.string.delete,(d,w)->change(key,null)).show());
                remove.setContentDescription(getString(R.string.delete)+" "+key);
                remove.setLayoutParams(new LinearLayout.LayoutParams(dp(48),dp(48)));
            }
        }catch(Exception e){label(computers,getString(R.string.storage),15,ORANGE,false,8);}
        previous="";
    }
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
        l.setBackground(shape(CARD,14));l.setPadding(dp(18),dp(17),dp(18),dp(18));
        return add(root,l,12,-1);
    }
    private Button button(LinearLayout parent,String s,boolean primary,View.OnClickListener onClick){
        Button b=new Button(this);b.setText(s);b.setAllCaps(false);b.setTextSize(15);
        style(b,primary);
        b.setOnClickListener(onClick);return add(parent,b,12,50);
    }
    @Override protected void attachBaseContext(Context base){
        super.attachBaseContext(Language.localized(base));
    }
    private void chooseLanguage(){
        String active=Language.current(this);
        new AlertDialog.Builder(this).setTitle(R.string.language)
            .setSingleChoiceItems(new String[]{"Русский","English"},active.equals("ru")?0:1,(dialog,which)->{
                dialog.dismiss();
                String code=which==0?"ru":"en";
                getSharedPreferences("link",0).edit().putString("language",code).apply();
                if(!active.equals(code)){
                    if(LinkService.running)command(LinkService.REFRESH,null);
                    recreate();
                }
            }).show();
    }
    @Override public void onCreate(Bundle b){
        prefs=getSharedPreferences("link",0);
        boolean light=prefs.getBoolean("light",false);
        if(light){
            setTheme(android.R.style.Theme_Material_Light_NoActionBar);
            BG=0xffeff3f7;CARD=Color.WHITE;SOFT=0xff485c70;WHITE=0xff152036;
            secondary=0xffe6edf4;MINT=0xff006857;ORANGE=0xff9f4000;
        }
        super.onCreate(b);
        if(light)getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR|View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
        accent=prefs.getInt("accent",MINT);ink=contrast(accent);
        double ratio=(Color.luminance(accent)+.05)/(Color.luminance(CARD)+.05);
        if(ratio>=4.5||ratio<=1/4.5)MINT=accent;
        ScrollView scroll=new ScrollView(this);scroll.setBackgroundColor(BG);
        root=new LinearLayout(this);root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(dp(16),dp(12),dp(16),dp(20));scroll.addView(root);
        scroll.setOnApplyWindowInsetsListener((v,in)->{
            v.setPadding(in.getSystemWindowInsetLeft(),in.getSystemWindowInsetTop(),in.getSystemWindowInsetRight(),in.getSystemWindowInsetBottom());
            return in;
        });
        setContentView(scroll);
        LinearLayout row=add(root,new LinearLayout(this),0,-1);
        row.setGravity(Gravity.CENTER_VERTICAL);
        TextView brand=label(row,"GlucoPulse Link",16,MINT,true,0);
        brand.setLetterSpacing(.01f);
        brand.setLayoutParams(new LinearLayout.LayoutParams(0,-2,1));
        Button languages=button(row,Language.current(this).equals("ru")?"Русский ▾":"English ▾",false,v->chooseLanguage());
        languages.setContentDescription(getString(R.string.language));
        languages.setLayoutParams(new LinearLayout.LayoutParams(dp(116),dp(48)));
        LinearLayout net=card();
        status=label(net,"",18,WHITE,true,0);
        address=label(net,"",17,MINT,true,8);address.setTextIsSelectable(true);
        detail=label(net,"",14,SOFT,false,7);
        route=label(net,"",13,SOFT,false,6);
        login=button(net,getString(R.string.sign_in),true,v->{
            String link=LinkService.login;
            if(LoginUrl.valid(link)){
                try{startActivity(new Intent(Intent.ACTION_VIEW,Uri.parse(link)));}
                catch(ActivityNotFoundException e){toast(getString(R.string.browser));}
            }
        });
        start=button(net,getString(R.string.setup),true,v->{
            if(LinkService.running) command(LinkService.STOP,null);
            else{
                if(Build.VERSION.SDK_INT>=33&&checkSelfPermission("android.permission.POST_NOTIFICATIONS")!=0)
                    requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"},7);
                command(null,null);
            }
        });
        Button timeout=button(net,idleLabel(),false,v->{
            int[] minutes={15,20,30,60,0};
            String[] labels={"15","20","30","60",tr("Never","Никогда")};
            new AlertDialog.Builder(this).setTitle(tr("Idle time (minutes)","Простой (минуты)"))
                .setItems(labels,(d,index)->{
                    prefs.edit().putBoolean("autoStop",minutes[index]!=0).putInt("idleMinutes",minutes[index]).apply();
                    ((Button)v).setText(idleLabel());
                    if(LinkService.running)command("timer",null);
                }).show();
        });
        Switch prefer=add(net,new Switch(this),4,-1);
        prefer.setMinHeight(dp(48));prefer.setText(R.string.physical);prefer.setTextColor(WHITE);
        prefer.setChecked(prefs.getBoolean("physical",false));
        prefer.setOnCheckedChangeListener((v,checked)->{
            prefs.edit().putBoolean("physical",checked).apply();
            if(LinkService.running)command(LinkService.REFRESH,null);
        });
        LinearLayout devices=card();
        label(devices,getString(R.string.devices),18,WHITE,true,0);
        computers=add(devices,new LinearLayout(this),4,-1);computers.setOrientation(LinearLayout.VERTICAL);
        drawDevices();
        ip=new EditText(this);ip.setSingleLine(true);ip.setHint(getString(R.string.computer_ip));
        ip.setHintTextColor(SOFT);ip.setTextColor(WHITE);ip.setTextSize(16);ip.setId(100);
        ip.setInputType(android.text.InputType.TYPE_CLASS_TEXT|android.text.InputType.TYPE_TEXT_VARIATION_URI|android.text.InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        ip.setImeOptions(EditorInfo.IME_ACTION_DONE);
        ip.setOnEditorActionListener((v,a,event)->{if(a==EditorInfo.IME_ACTION_DONE){submit();return true;}return false;});
        add(devices,ip,10,52);
        pair=button(devices,getString(R.string.pair),true,v->submit());
        button(devices,tr("Scan computer QR code","Сканировать QR-код компьютера"),false,v->{
            if(!LinkService.waiting){toast(tr("Start sharing and sign in first","Сначала включите передачу и войдите в Tailscale"));return;}
            if(checkSelfPermission(android.Manifest.permission.CAMERA)!=0)
                requestPermissions(new String[]{android.Manifest.permission.CAMERA},19);
            else scan();
        });
        LinearLayout direct=card();
        label(direct,tr("Local connection","Локальное подключение"),17,WHITE,true,0);
        preference(direct,"wifi19",tr("Allow encrypted Wi-Fi","Разрешить защищённый Wi-Fi"));
        label(direct,tr("First connect through Tailscale. Selected computers can switch to Wi-Fi automatically.",
            "Первое подключение через Tailscale. Выбранные компьютеры смогут автоматически перейти на Wi-Fi."),13,SOFT,false,4);
        preference(direct,"syncPause",tr("Allow selected computers to sync snoozes","Разрешить выбранным ПК синхронизацию отсрочек"));
        preference(direct,"details19",tr("Share battery and sensor date","Передавать заряд и дату сенсора"));
        TextView expiry=label(direct,expiryLabel(),14,SOFT,false,6);
        button(direct,tr("Set sensor end time","Указать окончание работы сенсора"),false,v->{
            java.util.Calendar cal=java.util.Calendar.getInstance();
            new DatePickerDialog(this,(d,y,m,day)->{
                cal.set(y,m,day);
                new TimePickerDialog(this,(t,h,min)->{
                    cal.set(java.util.Calendar.HOUR_OF_DAY,h);cal.set(java.util.Calendar.MINUTE,min);
                    cal.set(java.util.Calendar.SECOND,0);
                    prefs.edit().putLong("expiry19",cal.getTimeInMillis()).apply();
                    expiry.setText(expiryLabel());PhoneInfo.refresh(this);
                },cal.get(java.util.Calendar.HOUR_OF_DAY),cal.get(java.util.Calendar.MINUTE),true).show();
            },cal.get(java.util.Calendar.YEAR),cal.get(java.util.Calendar.MONTH),cal.get(java.util.Calendar.DAY_OF_MONTH)).show();
        });
        button(direct,tr("Clear date","Убрать дату"),false,v->{
            prefs.edit().remove("expiry19").apply();expiry.setText(expiryLabel());PhoneInfo.refresh(this);
        });
        LinearLayout source=card();
        label(source,getString(R.string.source),17,WHITE,true,0);
        sensor=label(source,"",14,SOFT,false,6);
        button(source,getString(R.string.check),false,v->testSensor());
        Switch history=add(source,new Switch(this),8,-1);
        history.setText(tr("Share up to 24 h with selected PCs","История за 24 ч для выбранных ПК"));
        history.setTextColor(WHITE);history.setMinHeight(dp(48));
        File flag=new File(getFilesDir(),"glucopulse-phone/history.enabled");
        history.setChecked(flag.exists());
        history.setOnCheckedChangeListener((v,on)->{
            try{
                if(on){flag.getParentFile().mkdirs();flag.createNewFile();}
                else flag.delete();
            }catch(IOException ignored){}
            if(flag.exists()!=on){history.setChecked(!on);toast(getString(R.string.storage));}
        });
        Switch backup=add(source,new Switch(this),8,-1);
        backup.setText(tr("Backup via xDrip+ Content Provider","Резерв через Content Provider xDrip+"));
        backup.setTextColor(WHITE);backup.setMinHeight(dp(48));
        backup.setChecked(prefs.getBoolean("backup",false));
        backup.setOnCheckedChangeListener((v,on)->{
            prefs.edit().putBoolean("backup",on).apply();
            if(LinkService.running)command(LinkService.REFRESH,null);
        });
        label(source,tr("Optional. Requires Content Provider in xDrip+. This may allow other apps to read data. Keep write access off.",
            "Необязательно. Нужен Content Provider в xDrip+. Другие приложения тоже могут получить доступ к данным. Не включайте запись."),13,SOFT,false,6);
        button(source,tr("Run connection checks","Проверить подключение"),false,v->{
            showChecks=true;testSensor();
        });
        button(source,tr("Diagnostics","Диагностика"),false,v->diagnostics());
        help=label(source,getString(R.string.instructions),14,SOFT,false,8);
        help.setVisibility(View.GONE);
        LinearLayout alerts=card();
        label(alerts,tr("xDrip+ service alerts","Уведомления о сбоях xDrip+"),17,WHITE,true,0);
        preference(alerts,"sourceAlerts",tr("Remind me about outages","Напоминать о сбоях"));
        button(alerts,tr("Test outage notification","Проверить уведомление о сбое"),false,v->{
            NotificationManager nm=getSystemService(NotificationManager.class);
            LinkService.createAlertChannels(this,nm);
            String channel=LinkService.alertChannel(prefs);
            if(!nm.areNotificationsEnabled() || nm.getNotificationChannel(channel).getImportance()==NotificationManager.IMPORTANCE_NONE){
                toast(tr("Allow notifications in Android settings","Разрешите уведомления в настройках Android"));return;
            }
            nm.notify(21,new Notification.Builder(this,channel).setSmallIcon(R.drawable.status)
                .setContentTitle(tr("GlucoPulse · Test","GlucoPulse · Тест"))
                .setContentText(tr("Simulated xDrip+ outage","Имитация сбоя xDrip+")).setTimeoutAfter(30000).build());
        });
        button(alerts,tr("Repeat (minutes)","Повтор (минуты)"),false,v->{
            String[] values={"5","10","15","30","60"};
            new AlertDialog.Builder(this).setSingleChoiceItems(values,java.util.Arrays.asList(values).indexOf(""+prefs.getInt("sourceRepeat",15)),(d,i)->{
                prefs.edit().putInt("sourceRepeat",Integer.parseInt(values[i])).apply();d.dismiss();
                if(LinkService.running)command(LinkService.REFRESH,null);
            }).show();
        });
        for(String key:new String[]{"weekday","weekend"}){
            preference(alerts,key,key.equals("weekday")?tr("Quiet weekdays","Тихо по будням"):tr("Quiet weekends","Тихо по выходным"));
            LinearLayout timeRow=add(alerts,new LinearLayout(this),0,-1);
            for(String part:new String[]{"From","To"}){
                String field=key+part;
                Button time=button(timeRow,timeLabel(field),false,v->{
                    int minutes=prefs.getInt(field,part.equals("From")?1320:420);
                    new TimePickerDialog(this,(d,h,m)->{
                        prefs.edit().putInt(field,h*60+m).apply();((Button)v).setText(timeLabel(field));
                    },minutes/60,minutes%60,true).show();
                });
                time.setLayoutParams(new LinearLayout.LayoutParams(0,dp(48),1));
            }
        }
        resumeAlert=button(alerts,"",false,v->command("resumeAlert",null));
        label(alerts,tr("History is in Diagnostics. Glucose alerts stay in xDrip+.",
            "История в разделе «Диагностика». Оповещения о сахаре настраиваются в xDrip+."),13,SOFT,false,4);
        LinearLayout appearance=card();
        Switch theme=add(appearance,new Switch(this),0,48);
        theme.setText(R.string.light);theme.setTextColor(WHITE);
        theme.setChecked(light);
        theme.setOnCheckedChangeListener((v,checked)->{
            prefs.edit().putBoolean("light",checked).apply();recreate();
        });
        button(appearance,getString(R.string.accent)+String.format("  #%06X",accent&0xffffff),true,v->chooseAccent());
        LinearLayout updates=card();
        label(updates,getString(R.string.updates)+" · "+Updates.installed(this),17,MINT,true,0);
        Switch daily=add(updates,new Switch(this),8,-1);
        daily.setMinHeight(dp(48));daily.setText(R.string.daily);daily.setTextColor(WHITE);
        daily.setChecked(prefs.getBoolean("dailyUpdates",true));
        daily.setOnCheckedChangeListener((v,checked)->{
            prefs.edit().putBoolean("dailyUpdates",checked).apply();
            if(checked)Updates.check(this,false);
        });
        betaUpdates=add(updates,new CheckBox(this),4,-1);
        betaUpdates.setMinHeight(dp(48));betaUpdates.setTextColor(WHITE);
        betaUpdates.setText(tr("Receive Beta updates","Получать обновления из Beta"));
        betaUpdates.setChecked(prefs.getBoolean("betaUpdates",false));
        betaUpdates.setOnCheckedChangeListener((v,checked)->{
            prefs.edit().putBoolean("betaUpdates",checked).apply();
            Updates.channelChanged(this);renderUpdates();
        });
        updateStatus=label(updates,"",14,SOFT,false,4);
        checkUpdates=button(updates,getString(R.string.check_updates),false,v->{
            Updates.check(this,true);
            renderUpdates();
        });
        release=button(updates,"",true,v->{
            String version=Updates.available;
            if(version.isEmpty())return;
            new AlertDialog.Builder(this).setTitle("GlucoPulse "+version)
                .setMessage((Updates.notes.isEmpty()?"":Updates.notes+"\n\n")+tr("Download and verify the update? Android will ask you to confirm installation. If prompted, allow installs and tap again.",
                "Скачать и проверить обновление? Android попросит подтвердить установку. Если потребуется разрешение, выдайте его и повторите нажатие."))
                .setPositiveButton(android.R.string.ok,(d,w)->Updates.install(this,version))
                .setNegativeButton(android.R.string.cancel,null).show();
        });
        label(root,getString(R.string.background),13,SOFT,false,10);
        if(getSharedPreferences("link",0).getBoolean("enabled",false)&&!LinkService.running)command(null,null);
    }
    private String timeLabel(String key){
        boolean start=key.endsWith("From");
        int v=prefs.getInt(key,start?1320:420);
        return (start?tr("From ","С "):tr("To ","До "))+String.format(java.util.Locale.ROOT,"%02d:%02d",v/60,v%60);
    }
    private String expiryLabel(){
        long stamp=prefs.getLong("expiry19",0);
        return tr("Sensor end (manual) · ","Окончание (вручную) · ")+(stamp==0?"—":android.text.format.DateFormat.format("dd.MM.yyyy HH:mm",stamp));
    }
    private void preference(LinearLayout parent,String key,String title){
        Switch sw=add(parent,new Switch(this),6,-1);
        sw.setText(title);sw.setTextColor(WHITE);sw.setMinHeight(dp(48));sw.setChecked(prefs.getBoolean(key,key.equals("sourceAlerts")));
        sw.setOnCheckedChangeListener((v,on)->{prefs.edit().putBoolean(key,on).apply();PhoneInfo.refresh(this);if(key.equals("sourceAlerts")&&LinkService.running)command(LinkService.REFRESH,null);});
    }
    private void scan(){startActivityForResult(new Intent(this,PairCamera.class),19);}
    @Override public void onRequestPermissionsResult(int request,String[] permissions,int[] grants){
        super.onRequestPermissionsResult(request,permissions,grants);
        if(request==19 && grants.length>0 && grants[0]==0)scan();
    }
    private String idleLabel(){
        return tr("Auto-stop · ","Автоотключение · ")+(prefs.getBoolean("autoStop",true)?
            prefs.getInt("idleMinutes",20)+tr(" min"," мин"):tr("Never","Никогда"));
    }
    private boolean showChecks;
    private void checks(String result,boolean fresh){
        boolean selected=false;
        try{selected=Devices.active(Devices.load(this));}catch(Exception e){toast(getString(R.string.storage));return;}
        boolean wifi=prefs.getBoolean("wifi19",false);
        boolean notifications=getSystemService(NotificationManager.class).areNotificationsEnabled();
        boolean recent=LinkService.lastRequest>0 && SystemClock.elapsedRealtime()-LinkService.lastRequest<360000;
        String text="1. xDrip+ · "+result+(fresh?"":"\n"+getString(R.string.instructions))+
            "\n\n2. Tailscale · "+getString(LinkService.text)+
            (LinkService.running && !LinkService.phone.isEmpty()?"":tr("\nStart sharing and sign in.","\nВключите передачу и войдите в аккаунт."))+
            "\n\n3. Wi-Fi · "+(!wifi?tr("Optional, off","Выключен, необязателен"):PhoneInfo.wifi(this).isEmpty()?
                tr("Connect to a private Wi-Fi network","Подключитесь к частной сети Wi-Fi"):tr("Private address available","Есть локальный адрес"))+
            "\n\n4. "+tr("Desktop access","Доступ ПК")+" · "+(!selected?tr("Select a paired computer","Выберите привязанный ПК"):
                recent?tr("Recent request","Есть свежий запрос"):tr("Press Refresh on your computer","Нажмите «Обновить» на ПК"))+
            "\n\n5. "+tr("Notifications","Уведомления")+" · "+(notifications?"✓":tr("Allow in Android settings","Разрешите в настройках Android"));
        new AlertDialog.Builder(this).setTitle(tr("Connection checks","Проверка подключения")).setMessage(text)
            .setPositiveButton(android.R.string.ok,null).setNeutralButton(tr("Retry","Повторить"),(d,w)->{showChecks=true;testSensor();}).show();
    }
    private void diagnostics(){
        android.net.ConnectivityManager cm=getSystemService(android.net.ConnectivityManager.class);
        android.net.NetworkCapabilities caps=cm.getNetworkCapabilities(cm.getActiveNetwork());
        boolean online=caps!=null && caps.hasCapability(android.net.NetworkCapabilities.NET_CAPABILITY_VALIDATED);
        boolean restricted=Build.VERSION.SDK_INT>=28 && getSystemService(ActivityManager.class).isBackgroundRestricted();
        String backup=!prefs.getBoolean("backup",false)?tr("Off","Выкл."):BackupSource.available?
            tr("Available","Доступен"):tr("No fresh data","Нет свежих данных");
        String report=Diagnostics.report(this);
        String msg=tr("Internet","Интернет")+" · "+(online?"✓":"—")+"\n"+
            tr("Background restrictions","Ограничения фона")+" · "+(restricted?tr("Yes","Есть"):tr("No","Нет"))+
            "\nTailscale · "+getString(LinkService.text)+"\n"+(LinkService.running?route.getText():"")+"\nxDrip+ · "+sensor.getText()+
            "\n"+tr("Backup","Резерв")+" · "+backup+(LinkService.usingBackup?tr(" (in use)"," (используется)"):"")+
            "\n\n"+tr("Events · 24 h","События · 24 ч")+"\n"+report;
        new AlertDialog.Builder(this).setTitle(tr("Diagnostics","Диагностика")).setMessage(msg)
            .setPositiveButton(android.R.string.ok,null)
            .setNeutralButton(tr("Export log","Экспорт журнала"),(d,w)->startActivityForResult(
                new Intent(Intent.ACTION_CREATE_DOCUMENT).setType("text/plain").addCategory(Intent.CATEGORY_OPENABLE)
                    .putExtra(Intent.EXTRA_TITLE,"GlucoPulse.txt"),18))
            .setNegativeButton(R.string.check,(d,w)->testSensor()).show();
    }
    @Override protected void onActivityResult(int request,int result,Intent data){
        super.onActivityResult(request,result,data);
        if(request==19 && result==RESULT_OK && data!=null && LinkService.waiting){
            String[] parts=data.getStringExtra("code").split(":");
            new AlertDialog.Builder(this).setTitle(tr("Share with this computer?","Разрешить передачу на компьютер?"))
                .setMessage(parts[1]).setNegativeButton(android.R.string.cancel,null)
                .setPositiveButton(android.R.string.ok,(d,w)->{
                    if(LinkService.waiting)startService(new Intent(this,LinkService.class).setAction(LinkService.PAIR)
                        .putExtra("address",parts[1]).putExtra("code",parts[2]));
                }).show();
        }
        if(request==18 && result==RESULT_OK && data!=null && data.getData()!=null){
            try(OutputStream out=getContentResolver().openOutputStream(data.getData())){
                out.write(Diagnostics.report(this).getBytes(java.nio.charset.StandardCharsets.UTF_8));
            }catch(Exception e){toast(getString(R.string.storage));}
        }
    }
    private void toast(String message){Toast.makeText(this,message,Toast.LENGTH_LONG).show();}
    private void submit(){
        String s=ip.getText().toString().trim();
        if(!LinkService.IP.matcher(s).matches()){ip.setError(getString(R.string.invalid_address));return;}
        getSystemService(InputMethodManager.class).hideSoftInputFromWindow(ip.getWindowToken(),0);
        if(LinkService.waiting)command(LinkService.PAIR,s);
    }
    private void command(String action,String value){
        boolean on=!LinkService.STOP.equals(action);
        if(action==null||!on)prefs.edit().putBoolean("enabled",on).putBoolean("idle",false).apply();
        Intent i=new Intent(this,LinkService.class).setAction(action).putExtra("address",value);
        try{if(on)startForegroundService(i);else stopService(i);}
        catch(RuntimeException e){toast(getString(R.string.blocked));}
    }
    private int retrySeconds=5;
    private final Runnable recheck=this::testSensor;
    private boolean visible;
    private String probe() throws IOException,JSONException {
        HttpURLConnection c=(HttpURLConnection)new URL("http://127.0.0.1:17580/sgv.json?count=1").openConnection(Proxy.NO_PROXY);
        try{
            c.setConnectTimeout(2500);c.setReadTimeout(2500);
            c.setInstanceFollowRedirects(false);c.setUseCaches(false);
            c.setRequestProperty("Connection","close");
            int code=c.getResponseCode();
            if(code!=200)return getString(R.string.http_code,code);
            try(InputStream in=c.getInputStream()){
                ByteArrayOutputStream data=new ByteArrayOutputStream();byte[] part=new byte[2048];
                for(int n;(n=in.read(part))!=-1;){
                    if(data.size()+n>65536)return getString(R.string.sensor_error);
                    data.write(part,0,n);
                }
                JSONArray a=new JSONArray(data.toString("UTF-8"));
                if(a.length()==0)return getString(R.string.empty);
                JSONObject row=a.getJSONObject(0);
                long date=row.getLong("date"),value=row.getLong("sgv");
                if(value<20||value>1000||date<=0)return getString(R.string.sensor_error);
                if(System.currentTimeMillis()-date>=900000L)return getString(R.string.stale);
                return getString(R.string.received)+android.text.format.DateFormat.format("HH:mm",date);
            }
        }finally{c.disconnect();}
    }
    private void testSensor(){
        if(testing)return;
        testing=true;
        ui.removeCallbacks(recheck);
        sensor.setText(R.string.checking_sensor);
        new Thread(()->{
            String msg=getString(R.string.no_service);
            for(int i=0;i<2;i++){
                if(i>0)SystemClock.sleep(400);
                try{msg=probe();}
                catch(SocketTimeoutException e){msg=getString(R.string.timeout);}
                catch(IOException e){msg=getString(R.string.no_service);}
                catch(JSONException e){msg=getString(R.string.sensor_error);}
                if(msg.startsWith(getString(R.string.received))||msg.equals(getString(R.string.empty))||msg.equals(getString(R.string.stale)))break;
            }
            final String result=msg;
            ui.post(()->{
                testing=false;
                if(!visible)return;
                boolean fresh=result.startsWith(getString(R.string.received));
                boolean online=fresh||result.equals(getString(R.string.empty))||result.equals(getString(R.string.stale));
                help.setVisibility(online?View.GONE:View.VISIBLE);
                if(showChecks){showChecks=false;checks(result,fresh);}
                sensor.setText(result);sensor.setTextColor(fresh?MINT:ORANGE);
                if(!fresh){
                    ui.postDelayed(recheck,retrySeconds*1000L);
                    retrySeconds=Math.min(60,retrySeconds*2);
                }else retrySeconds=5;
            });
        },"xDrip check").start();
    }
    private void renderUpdates(){
        String key=Updates.progress+"/"+Updates.checking+"/"+Updates.status+"/"+Updates.available;
        if(key.equals(previousUpdate))return;
        previousUpdate=key;
        betaUpdates.setEnabled(!Updates.checking && Updates.progress<0);
        checkUpdates.setEnabled(!Updates.checking);
        checkUpdates.setText(Updates.checking?R.string.checking_update:R.string.check_updates);
        updateStatus.setVisibility(Updates.status==0||Updates.checking?View.GONE:View.VISIBLE);
        if(Updates.status!=0)updateStatus.setText(Updates.status);
        release.setVisibility(Updates.available.isEmpty()?View.GONE:View.VISIBLE);
        release.setEnabled(Updates.progress<0);
        release.setText(Updates.progress>=0?Updates.progress+"%":tr("Download and install ","Скачать и установить ")+Updates.available);
    }
    private final Runnable tick=new Runnable(){public void run(){
        Updates.check(MainActivity.this,false);
        renderUpdates();
        long left=LinkService.snoozeUntil-SystemClock.elapsedRealtime();
        resumeAlert.setVisibility(left>0 && LinkService.running?View.VISIBLE:View.GONE);
        if(left>0)resumeAlert.setText(tr("Resume · ","Возобновить · ")+((left+59999)/60000)+tr(" min"," мин"));
        if(revision!=Devices.revision){
            if(LinkService.text==R.string.enabled)ip.setText("");
            drawDevices();
        }
        for(String key:seen.keySet()){
            Long stamp=LinkService.requests.get(key);
            String age=stamp==null?tr("No requests","Запросов нет"):getString(R.string.request_age,Math.max(0L,(System.currentTimeMillis()-stamp)/1000));
            TextView activity=seen.get(key);
            boolean selected=((CheckBox)activity.getTag()).isChecked();
            boolean recent=stamp!=null && System.currentTimeMillis()>=stamp && System.currentTimeMillis()-stamp<360000;
            String state=!selected?tr("Disabled","Отключён"):!LinkService.running?tr("Sharing off","Передача выключена"):
                recent?tr("Recent activity","Есть запросы"):tr("Waiting","Ожидание");
            activity.setText(key+" · "+state+"\n"+age);
        }
        boolean on=LinkService.running,ready=LinkService.text==R.string.enabled,wait=LinkService.waiting;
        String current=LinkService.text+"|"+LinkService.phone+"|"+revision+"|"+on+"|"+wait+"|"+LinkService.login.isEmpty();
        ui.postDelayed(this,800);
        route.setVisibility(on?View.VISIBLE:View.GONE);
        if(on){
            String network=getString(LinkService.recovering?
                (prefs.getBoolean("autoStop",true)?R.string.recovering:R.string.connecting):
                LinkService.physical?R.string.underlying:R.string.system_route);
            if(LinkService.lastRequest>0){
                long seconds=(SystemClock.elapsedRealtime()-LinkService.lastRequest)/1000;
                network+="\n"+getString(R.string.request_age,seconds);
            }
            if(LinkService.sourceError!=0)
                network+="\n"+getString(R.string.last_source,getString(LinkService.sourceError));
            if(LinkService.usingBackup)network+="\n"+tr("Backup active","Работает резерв");
            route.setText(network);
        }
        if(current.equals(previous))return;
        previous=current;
        status.setText(!on&&prefs.getBoolean("idle",false)?R.string.stopped:LinkService.text);status.setTextColor(ready?MINT:WHITE);
        address.setVisibility(LinkService.phone.isEmpty()?View.GONE:View.VISIBLE);
        address.setText(getString(R.string.phone_ip)+LinkService.phone);
        detail.setText(getString(ready?R.string.enter_phone:wait?R.string.select:on?R.string.account_help:saved?R.string.resume_help:R.string.setup_help));
        login.setVisibility(LinkService.login.isEmpty()?View.GONE:View.VISIBLE);
        ip.setVisibility(wait?View.VISIBLE:View.GONE);pair.setVisibility(wait?View.VISIBLE:View.GONE);
        start.setText(on?R.string.stop:saved?R.string.resume:R.string.setup);
        style(start,!on);
    }};
    @Override protected void onResume(){super.onResume();visible=true;tick.run();testSensor();}
    @Override protected void onPause(){visible=false;ui.removeCallbacks(recheck);ui.removeCallbacks(tick);super.onPause();}
}
