vlib modelsim_lib/work
vlib modelsim_lib/msim

vlib modelsim_lib/msim/xilinx_vip
vlib modelsim_lib/msim/axi_infrastructure_v1_1_0
vlib modelsim_lib/msim/axi_vip_v1_1_17
vlib modelsim_lib/msim/processing_system7_vip_v1_0_19
vlib modelsim_lib/msim/xil_defaultlib
vlib modelsim_lib/msim/generic_baseblocks_v2_1_2
vlib modelsim_lib/msim/fifo_generator_v13_2_10
vlib modelsim_lib/msim/axi_data_fifo_v2_1_30
vlib modelsim_lib/msim/axi_register_slice_v2_1_31
vlib modelsim_lib/msim/axi_protocol_converter_v2_1_31
vlib modelsim_lib/msim/lib_cdc_v1_0_3
vlib modelsim_lib/msim/proc_sys_reset_v5_0_15

vmap xilinx_vip modelsim_lib/msim/xilinx_vip
vmap axi_infrastructure_v1_1_0 modelsim_lib/msim/axi_infrastructure_v1_1_0
vmap axi_vip_v1_1_17 modelsim_lib/msim/axi_vip_v1_1_17
vmap processing_system7_vip_v1_0_19 modelsim_lib/msim/processing_system7_vip_v1_0_19
vmap xil_defaultlib modelsim_lib/msim/xil_defaultlib
vmap generic_baseblocks_v2_1_2 modelsim_lib/msim/generic_baseblocks_v2_1_2
vmap fifo_generator_v13_2_10 modelsim_lib/msim/fifo_generator_v13_2_10
vmap axi_data_fifo_v2_1_30 modelsim_lib/msim/axi_data_fifo_v2_1_30
vmap axi_register_slice_v2_1_31 modelsim_lib/msim/axi_register_slice_v2_1_31
vmap axi_protocol_converter_v2_1_31 modelsim_lib/msim/axi_protocol_converter_v2_1_31
vmap lib_cdc_v1_0_3 modelsim_lib/msim/lib_cdc_v1_0_3
vmap proc_sys_reset_v5_0_15 modelsim_lib/msim/proc_sys_reset_v5_0_15

vlog -work xilinx_vip  -incr -mfcu  -sv -L axi_vip_v1_1_17 -L processing_system7_vip_v1_0_19 -L xilinx_vip "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/hdl/axi4stream_vip_axi4streampc.sv" \
"D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/hdl/axi_vip_axi4pc.sv" \
"D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/hdl/xil_common_vip_pkg.sv" \
"D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/hdl/axi4stream_vip_pkg.sv" \
"D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/hdl/axi_vip_pkg.sv" \
"D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/hdl/axi4stream_vip_if.sv" \
"D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/hdl/axi_vip_if.sv" \
"D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/hdl/clk_vip_if.sv" \
"D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/hdl/rst_vip_if.sv" \

vlog -work axi_infrastructure_v1_1_0  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl/axi_infrastructure_v1_1_vl_rfs.v" \

vlog -work axi_vip_v1_1_17  -incr -mfcu  -sv -L axi_vip_v1_1_17 -L processing_system7_vip_v1_0_19 -L xilinx_vip "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/4d04/hdl/axi_vip_v1_1_vl_rfs.sv" \

vlog -work processing_system7_vip_v1_0_19  -incr -mfcu  -sv -L axi_vip_v1_1_17 -L processing_system7_vip_v1_0_19 -L xilinx_vip "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl/processing_system7_vip_v1_0_vl_rfs.sv" \

vlog -work xil_defaultlib  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../bd/cnn_system/ip/cnn_system_processing_system7_0_0/sim/cnn_system_processing_system7_0_0.v" \

vlog -work generic_baseblocks_v2_1_2  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/0c28/hdl/generic_baseblocks_v2_1_vl_rfs.v" \

vlog -work fifo_generator_v13_2_10  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/1443/simulation/fifo_generator_vlog_beh.v" \

vcom -work fifo_generator_v13_2_10  -93  \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/1443/hdl/fifo_generator_v13_2_rfs.vhd" \

vlog -work fifo_generator_v13_2_10  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/1443/hdl/fifo_generator_v13_2_rfs.v" \

vlog -work axi_data_fifo_v2_1_30  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/9692/hdl/axi_data_fifo_v2_1_vl_rfs.v" \

vlog -work axi_register_slice_v2_1_31  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/92b2/hdl/axi_register_slice_v2_1_vl_rfs.v" \

vlog -work axi_protocol_converter_v2_1_31  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/3c06/hdl/axi_protocol_converter_v2_1_vl_rfs.v" \

vlog -work xil_defaultlib  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../bd/cnn_system/ip/cnn_system_auto_pc_0/sim/cnn_system_auto_pc_0.v" \

vlog -work xil_defaultlib  -incr -mfcu  -sv -L axi_vip_v1_1_17 -L processing_system7_vip_v1_0_19 -L xilinx_vip "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../bd/cnn_system/ipshared/deae/rtl/fixedpoint_pkg.sv" \
"../../../bd/cnn_system/ipshared/deae/rtl/cnn_top.sv" \
"../../../bd/cnn_system/ipshared/deae/rtl/conv_layer.sv" \
"../../../bd/cnn_system/ipshared/deae/rtl/fc_layer.sv" \
"../../../bd/cnn_system/ipshared/deae/rtl/flatten.sv" \
"../../../bd/cnn_system/ipshared/deae/rtl/maxpool.sv" \
"../../../bd/cnn_system/ipshared/deae/rtl/neuron.sv" \
"../../../bd/cnn_system/ipshared/deae/rtl/axi_wrapper.sv" \
"../../../bd/cnn_system/ip/cnn_system_axi_wrapper_0_0/sim/cnn_system_axi_wrapper_0_0.sv" \

vcom -work lib_cdc_v1_0_3  -93  \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/2a4f/hdl/lib_cdc_v1_0_rfs.vhd" \

vcom -work proc_sys_reset_v5_0_15  -93  \
"../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/3a26/hdl/proc_sys_reset_v5_0_vh_rfs.vhd" \

vcom -work xil_defaultlib  -93  \
"../../../bd/cnn_system/ip/cnn_system_rst_ps7_0_10M_0/sim/cnn_system_rst_ps7_0_10M_0.vhd" \

vlog -work xil_defaultlib  -incr -mfcu  "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/ec67/hdl" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/b28c/hdl" "+incdir+../../../bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+../../../../cnn_accelerator.gen/sources_1/bd/cnn_system/ipshared/deae/rtl/weights" "+incdir+D:/Users/mehme/Vivado/2024.1/data/xilinx_vip/include" \
"../../../bd/cnn_system/sim/cnn_system.v" \

vlog -work xil_defaultlib \
"glbl.v"

