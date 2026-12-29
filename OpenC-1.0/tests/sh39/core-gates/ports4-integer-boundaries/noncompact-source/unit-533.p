import system.memory;
import system.text;

struct Sh31TreeNode {usize item;Sh28Bytes path;bool directory;bool loaded;}
unsafe bool sh31_source_file(text name) {usize count=text.byte_length(name);return count>=2 && sh28_byte(name,count-2)==46 && (sh28_byte(name,count-1)==112 || sh28_byte(name,count-1)==80);}
unsafe ptr Sh31TreeNode sh31_node(ref Sh31Design design,usize index) {return reinterpret(ptr Sh31TreeNode,design.nodes+index*size_of(Sh31TreeNode));}
unsafe void sh31_tree_free(ref Sh28Host host,ref Sh31Design design) {
    if design.nodes!=null {usize index=0;while index<design.node_count {sh28_free((*sh31_node(design,index)).path);index=index+1;}memory.free(design.nodes);design.nodes=null;design.node_count=0;}
    if design.image_list!=0 {sh28_os(host,165,design.image_list,0,0,0,0,0);design.image_list=0;}
}
unsafe usize sh31_tree_insert(ref Sh28Host host,ref Sh28Gui gui,usize parent,text name,text path,bool directory) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if design.node_count>=2048 {return ~cast(usize,0);}
    usize index=design.node_count;ref Sh31TreeNode node=*sh31_node(design,index);node=Sh31TreeNode{item=0,path=sh28_bytes(text.byte_length(path)),directory=directory,loaded=false};sh28_set(node.path,path);
    ptr byte data=memory.alloc(72);sh28_workbench_zero(data,72);memory.store_usize(data,parent);memory.store_usize(data+8,~cast(usize,65532));sh28_u32(data,16,103);
    Sh28Bytes wide=sh28_wide(name);memory.store_usize(data+40,sh28_address(wide.data));usize image=1;if sh31_source_file(name) {image=2;}if directory {image=0;}sh28_u32(data,52,image);sh28_u32(data,56,image);if directory {sh28_u32(data,60,1);}memory.store_usize(data+64,index);
    node.item=sh28_os(host,34,gui.browser,4402,0,sh28_address(data),0,0);sh28_free(wide);memory.free(data);
    if node.item==0 {sh28_free(node.path);return ~cast(usize,0);}design.node_count=design.node_count+1;return index;
}
unsafe void sh31_tree_load(ref Sh28Host host,ref Sh28Gui gui,usize index) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);if index>=design.node_count {return;}ref Sh31TreeNode node=*sh31_node(design,index);if !node.directory || node.loaded {return;}node.loaded=true;
    Sh28Bytes pattern=sh28_bytes(32768);sh28_set(pattern,sh28_view(node.path));sh28_put(pattern,"\\*");Sh28Bytes wide=sh28_wide(sh28_view(pattern));sh28_free(pattern);
    ptr byte data=memory.alloc(592);sh28_workbench_zero(data,592);usize handle=sh28_os(host,52,sh28_address(wide.data),sh28_address(data),0,0,0,0);sh28_free(wide);
    if handle!=0 && handle!=~cast(usize,0) {
        Sh28Bytes name=sh28_bytes(4096);Sh28Bytes full=sh28_bytes(32768);
        while true {
            sh28_from_wide(name,data+44,260);
            if sh28_view(name)!="." && sh28_view(name)!=".." {
                sh28_set(full,sh28_view(node.path));sh28_put(full,"\\");sh28_put(full,sh28_view(name));
                if full.ok {sh31_tree_insert(host,gui,node.item,sh28_view(name),sh28_view(full),(sh28_read32(data,0)&16)!=0);}
            }
            if design.node_count>=2048 || sh28_os(host,53,handle,sh28_address(data),0,0,0,0)==0 {break;}
        }sh28_free(name);sh28_free(full);sh28_os(host,54,handle,0,0,0,0,0);
    }memory.free(data);
}
unsafe void sh31_tree_fill(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);text directory=sh28_view(workbench.project);if text.byte_length(directory)==0 {return;}
    if design.node_count>0 {
        Sh28Bytes prefix=sh28_bytes(32768);sh28_set(prefix,sh28_view(design.tree_root));sh28_put(prefix,"\\");bool retained=text.equal(directory,sh28_view(design.tree_root)) || sh28_prefix(directory,sh28_view(prefix));sh28_free(prefix);
        if retained {return;}
    }
    sh31_tree_directory(host,gui,directory);
}
unsafe void sh31_tree_directory(ref Sh28Host host,ref Sh28Gui gui,text directory) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);Sh28Bytes safe=sh28_bytes(32768);sh28_set(safe,directory);
    sh28_os(host,34,gui.browser,4353,0,~cast(usize,65535),0,0);
    if design.nodes!=null {usize index=0;while index<design.node_count {sh28_free((*sh31_node(design,index)).path);index=index+1;}}
    else {design.nodes=memory.alloc(2048*size_of(Sh31TreeNode));}
    design.node_count=0;design.pending_tree=~cast(usize,0);sh28_set(design.tree_root,sh28_view(safe));sh28_free(safe);text root_path=sh28_view(design.tree_root);
    usize root=sh31_tree_insert(host,gui,~cast(usize,65535),root_path,root_path,true);
    if root<design.node_count {sh31_tree_load(host,gui,root);sh28_os(host,34,gui.browser,4354,2,(*sh31_node(design,root)).item,0,0);}
}
unsafe void sh31_tree_images(ref Sh28Host host,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize size=sh31_density_value(design,16,20)*gui.dpi/96;usize images=sh28_os(host,163,size,size,25,3,1,0);if images==0 {return;}
    usize index=0;while index<3 {
        ptr byte info=memory.alloc(40);sh28_workbench_zero(info,40);sh28_u32(info,0,40);sh28_u32(info,4,size);sh28_u32(info,8,4294967296-size);sh28_u32(info,12,2097153);ptr byte output=memory.alloc(8);sh28_workbench_zero(output,8);
        usize bitmap=sh28_os(host,135,0,sh28_address(info),0,sh28_address(output),0,0);usize dc=sh28_os(host,134,0,0,0,0,0,0);
        if bitmap!=0 && dc!=0 {ptr byte pixels=sh28_pointer(memory.load_usize(output));sh28_workbench_zero(pixels,size*size*4);text name="file";if index==0 {name="project";}if index==2 {name="code";}
            usize icon_index=sh31_icon_find(name);ref Sh31Icon icon=*reinterpret(ptr Sh31Icon,design.icons+icon_index*size_of(Sh31Icon));usize left=sh31_icon_bound(icon_index,0);usize top=sh31_icon_bound(icon_index,1);usize width=sh31_icon_bound(icon_index,2);usize height=sh31_icon_bound(icon_index,3);
            usize row=0;while row<size {usize column=0;while column<size {ptr byte source=icon.pixels+((top+row*height/size)*48+left+column*width/size)*4;ptr byte target=pixels+(row*size+column)*4;usize alpha=cast(usize,cast(u8,*(source+3)));
                if alpha<16 {sh28_u32(target,0,16711935);}else {usize background=sh31_tone(design,16777215);usize channel=0;while channel<3 {usize shade=(background>>(channel*8))&255;*(target+channel)=cast(byte,cast(usize,cast(u8,*(source+channel)))+shade*(255-alpha)/255);channel=channel+1;}*(target+3)=cast(byte,255);}column=column+1;}row=row+1;}
            sh28_os(host,181,images,bitmap,16711935,0,0,0);}
        if dc!=0 {sh28_os(host,136,dc,0,0,0,0,0);}if bitmap!=0 {sh28_os(host,61,bitmap,0,0,0,0,0);}memory.free(output);memory.free(info);index=index+1;
    }
    sh28_os(host,34,gui.browser,4361,0,images,0,0);if design.image_list!=0 {sh28_os(host,165,design.image_list,0,0,0,0,0);}design.image_list=images;
    sh28_os(host,34,gui.browser,4381,0,sh28_rgb_windows(sh31_tone(design,16777215)),0,0);sh28_os(host,34,gui.browser,4382,0,sh28_rgb_windows(sh31_tone(design,1515561)),0,0);sh28_os(host,34,gui.browser,4379,sh31_density_value(design,22,26)*gui.dpi/96,0,0,0);
}
unsafe void sh31_tree_tick(ref Sh28Host host,ref Sh28Workbench workbench,ref Sh28Gui gui) {
    ref Sh31Design design=*reinterpret(ptr Sh31Design,gui.design);usize index=design.pending_tree;design.pending_tree=~cast(usize,0);
    if index>=design.node_count {return;}ref Sh31TreeNode node=*sh31_node(design,index);
    if node.directory {sh31_tree_load(host,gui,index);}else {sh28_workbench_open(host,workbench,sh28_view(node.path));}
}
