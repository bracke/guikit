with Interfaces.C;
with Interfaces.C.Strings;
with System;

--  Finder's open-document event through the Objective-C runtime. GLFW's
--  GLFWApplicationDelegate is registered when its library loads, before
--  glfwInit makes an instance of it NSApp's delegate, so a method added to
--  the class now is there for the events that launch brings. AppKit sends
--  application:openURLs: to a delegate that has it, in place of the older
--  openFile messages. Each objc_msgSend is imported with the exact types of
--  the method it calls, as Apple silicon requires of a call to it.
package body Glfw.Open_Requests.Host is
   use Interfaces.C;
   use Interfaces.C.Strings;
   use type System.Address;

   subtype Id is System.Address;
   Nil : constant Id := System.Null_Address;

   function Get_Class (Name : char_array) return Id
     with Import, Convention => C, External_Name => "objc_getClass";
   function Selector (Name : char_array) return Id
     with Import, Convention => C, External_Name => "sel_registerName";
   function Add_Method (Class, Name : Id; Implementation : System.Address; Types : char_array) return signed_char
     with Import, Convention => C, External_Name => "class_addMethod";

   function Send (Receiver, Name : Id) return Id
     with Import, Convention => C, External_Name => "objc_msgSend";
   function Send_Count (Receiver, Name : Id) return size_t
     with Import, Convention => C, External_Name => "objc_msgSend";
   function Send_Bool (Receiver, Name : Id) return signed_char
     with Import, Convention => C, External_Name => "objc_msgSend";
   function Send_Chars (Receiver, Name : Id) return chars_ptr
     with Import, Convention => C, External_Name => "objc_msgSend";
   function Send_Index (Receiver, Name : Id; Index : size_t) return Id
     with Import, Convention => C, External_Name => "objc_msgSend";
   function Send_Object (Receiver, Name : Id; Object : Id) return Id
     with Import, Convention => C, External_Name => "objc_msgSend";
   function Send_C_String (Receiver, Name : Id; Text : char_array) return Id
     with Import, Convention => C, External_Name => "objc_msgSend";
   procedure Send_Two (Receiver, Name : Id; First, Second : Id)
     with Import, Convention => C, External_Name => "objc_msgSend";
   procedure Send_None (Receiver, Name : Id)
     with Import, Convention => C, External_Name => "objc_msgSend";

   Delegate_Class : constant String := "GLFWApplicationDelegate";
   Open_URLs : constant String := "application:openURLs:";

   function Sel (Name : String) return Id is (Selector (To_C (Name)));

   --  application:openURLs: (NSApplication *, NSArray<NSURL *> *): each file
   --  URL's path, as UTF-8, to the queue. Nothing may unwind into AppKit.
   procedure Opened (Self, Command, Application, URLs : Id) with Convention => C;

   procedure Opened (Self, Command, Application, URLs : Id) is
      pragma Unreferenced (Self, Command, Application);
   begin
      if URLs = Nil then
         return;
      end if;
      for Position in 1 .. Send_Count (URLs, Sel ("count")) loop
         declare
            URL : constant Id := Send_Index (URLs, Sel ("objectAtIndex:"), Position - 1);
         begin
            if URL /= Nil and then Send_Bool (URL, Sel ("isFileURL")) /= 0 then
               declare
                  Path : constant Id := Send (URL, Sel ("path"));
                  Text : constant chars_ptr := (if Path = Nil then Null_Ptr else Send_Chars (Path, Sel ("UTF8String")));
               begin
                  if Text /= Null_Ptr then
                     Add (Value (Text));
                  end if;
               end;
            end if;
         end;
      end loop;
   exception
      when others => null;
   end Opened;

   Installed : Boolean := False;

   function Install return Boolean is
      Class : constant Id := Get_Class (To_C (Delegate_Class));
   begin
      if not Installed and then Class /= Nil then
         Installed := Add_Method (Class, Sel (Open_URLs), Opened'Address, To_C ("v@:@@")) /= 0;
      end if;
      return Installed;
   end Install;

   function Send (Paths : Path_Vectors.Vector) return Boolean is
      Pool : Id;
      Delegate, Items : Id;
   begin
      if not Installed then
         return False;
      end if;
      Pool := Send (Send (Get_Class (To_C ("NSAutoreleasePool")), Sel ("alloc")), Sel ("init"));
      Items := Send (Get_Class (To_C ("NSMutableArray")), Sel ("array"));
      for Path of Paths loop
         declare
            Text : constant Id := Send_C_String (Get_Class (To_C ("NSString")), Sel ("stringWithUTF8String:"),
                                                 To_C (Path));
         begin
            Items := Send_Object (Items, Sel ("arrayByAddingObject:"),
                                  Send_Object (Get_Class (To_C ("NSURL")), Sel ("fileURLWithPath:"), Text));
         end;
      end loop;
      Delegate := Send (Send (Get_Class (To_C (Delegate_Class)), Sel ("alloc")), Sel ("init"));
      Send_Two (Delegate, Sel (Open_URLs), Nil, Items);
      Send_None (Delegate, Sel ("release"));
      Send_None (Pool, Sel ("drain"));
      return True;
   end Send;
end Glfw.Open_Requests.Host;
