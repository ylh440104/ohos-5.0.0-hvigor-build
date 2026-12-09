# 与 ROS amcl 的差异

对照对象：`navigation/amcl`（ROS1 `amcl` 包，含 `pf` 库、`map` 库、`sensor` 模型）。

| 维度 | ROS amcl | 本实现 | 影响 |
|---|---|---|---|
| 地图来源 | `map_server` 发布 `nav_msgs/OccupancyGrid` | 应用内解析 PGM(P2/P5)+YAML，rawfile 加载 | 无 map_server、无 topic、无动态地图 |
| 坐标系 | 完整 tf 树（map/odom/base_link/laser） | 单机位姿，无 tf，激光与基座同原点 | 无外参标定，激光安装偏移不支持 |
| 运动模型 | `differential` / `omni` 两套，含 alpha1-4 | 里程计增量分解为 rot1/trans/rot2 后按 alpha1-4 采样 | 近似 omni，无差速专用模型 |
| 传感器模型 | `beam`、`likelihood_field`、`likelihood_field_prob` | `likelihood_field`（含 z_rand）与 `beam`（z_hit/z_short/z_max/z_rand） | 无 `likelihood_field_prob` 的 beam 概率跳变 |
| beam 模型细节 | 逐束计算，`max_beams` 可配 | 逐束 raycast，`beamStep` 抽束，`stepSize` 0.04 | 抽束会降低精度，换取速度 |
| 重采样 | 低方差采样 + 可选 KLD | 低方差采样 + KLD | 一致 |
| KLD 维度 | kd-tree 覆盖 (x, y, θ) | 0.5 m 网格只覆盖 (x, y) | 角度多峰时粒子数会被低估 |
| 恢复机制 | `recovery_alpha_slow/fast` + 随机注入 | 同一套 w_slow/w_fast，按比例注入自由栅格 | 一致，注入上限 50% |
| 初始位姿 | 参数给定协方差 / `global_localization` 服务 | 界面 局部 / Global 两种 | 无服务接口 |
| 输出 | `amcl_pose`（含协方差）、`particlecloud` | 界面显示估计、spread、粒子 | 无协方差矩阵、无 topic 发布 |
| 参数 | 大量 yaml 参数、动态重配置 | 代码内固定（AmclConfig 可改） | 无参数服务器 |
| 线程 | 独立线程 + 消息队列 | UI 定时器 100 ms 驱动 | 阻塞 UI 的风险更高 |
| 定位丢失判定 | `update_min_a/d`、`resample_interval` 等 | 无 | 静止时仍会更新 |

## 明确没有实现的部分

- tf 广播与监听
- `map_server`、`amcl_pose`、`particlecloud` 等 ROS 接口
- 激光外参、多激光融合
- 协方差输出与 `covariance` 参数
- `set_map` 动态换图
- `beam_skip`、`lambda_short` 自适应等 amcl 细节开关

## 一致的部分

- 粒子滤波主循环：预测 → 权重 → 归一化 → Neff → 自适应重采样
- w_slow/w_fast 的双指数平滑判据
- 低方差采样与重采样后的抖动
- 似然场用距离场加速，未知区域跳过
