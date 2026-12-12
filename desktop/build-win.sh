set -eu
ref=build/.NETFramework/v4.8
dotnet "$(dirname "$(which dotnet)")/sdk/$(dotnet --version)/Roslyn/bincore/csc.dll" -nologo -resource:ru.json,ru.json -nostdlib -target:winexe -optimize+ -out:GlucoPulse.exe -win32icon:Pulse.ico -lib:$ref -r:mscorlib.dll,System.dll,System.Core.dll,System.Drawing.dll,System.Windows.Forms.dll,System.Net.Http.dll,System.Runtime.Serialization.dll,System.Xml.dll Pulse.cs
